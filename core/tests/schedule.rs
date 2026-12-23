//! 중복·충돌 판정 (PRD 4.3·4.4, ADR 0007).

use c2c_core::calendar::EventTime;
use c2c_core::schedule::{ExistingEvent, ScheduleCheck, SourceCalendar, check_schedule};

const SEOUL: &str = "Asia/Seoul";

fn time(start: &str, end: &str) -> EventTime {
    let is_all_day = !start.contains('T');
    EventTime::from_local(start, end, is_all_day, SEOUL).unwrap()
}

/// 2026-10-29의 `HH:MM` 구간.
fn at(start: &str, end: &str) -> EventTime {
    time(&format!("2026-10-29T{start}"), &format!("2026-10-29T{end}"))
}

fn existing(title: &str, time: EventTime) -> ExistingEvent {
    ExistingEvent {
        title: title.to_string(),
        time,
        calendar: SourceCalendar {
            name: "개인".to_string(),
            is_birthdays: false,
            is_read_only: false,
        },
    }
}

fn day(start: &str, end: &str) -> EventTime {
    time(&format!("2026-10-{start}"), &format!("2026-10-{end}"))
}

fn check(title: &str, time: &EventTime, events: &[ExistingEvent]) -> ScheduleCheck {
    check_schedule(title, time, false, events).unwrap()
}

#[test]
fn duplicate_start_tolerance_is_fifteen_minutes_inclusive() {
    let cases = [
        ("18:44", false),
        ("18:45", true),
        ("19:00", true),
        ("19:15", true),
        ("19:16", false),
    ];
    for (start, is_duplicate) in cases {
        let events = [existing("저녁 약속", at(start, "21:00"))];
        let result = check("저녁 약속", &at("19:00", "20:00"), &events);
        assert_eq!(result.duplicate.is_some(), is_duplicate, "{start}");
        // 중복이 아니어도 시간은 겹친다. 중복이면 충돌로 다시 알리지 않는다
        assert_eq!(result.conflicts.is_empty(), is_duplicate, "{start}");
    }
}

#[test]
fn duplicate_titles_ignore_case_spacing_and_punctuation() {
    let cases = [
        ("저녁 약속", "저녁약속", true),
        ("  C2C 주간회의 ", "c2c 주간 회의", true),
        ("[팀] 회의", "팀 회의", true),
        ("저녁 약속", "점심 약속", false),
        // 부분 일치는 다른 일정일 수 있다
        ("회의", "주간 회의", false),
        // 기호만 있는 제목은 기호까지 같아야 한다
        ("!!!", "???", false),
        ("!!!", "!!!", true),
        ("", "", false),
        (" ", "!!!", false),
    ];
    for (title, other, is_duplicate) in cases {
        let events = [existing(other, at("19:00", "20:00"))];
        let result = check(title, &at("19:00", "20:00"), &events);
        assert_eq!(
            result.duplicate.is_some(),
            is_duplicate,
            "{title:?} / {other:?}"
        );
    }
}

/// macOS에서 온 한글 제목은 자모가 분리된 형태(NFD)일 수 있다.
#[test]
fn duplicate_titles_match_across_unicode_normalization() {
    let decomposed = "\u{1112}\u{116c}\u{110b}\u{1174}"; // 회의
    let events = [existing(decomposed, at("19:00", "20:00"))];
    let result = check("회의", &at("19:00", "20:00"), &events);
    assert_eq!(result.duplicate, Some(0));
}

#[test]
fn closest_duplicate_wins_and_the_rest_are_conflicts() {
    let events = [
        existing("회의", at("18:50", "19:30")),
        existing("회의", at("19:05", "19:30")),
        existing("회식", at("19:30", "21:00")),
    ];
    let result = check("회의", &at("19:00", "20:00"), &events);
    assert_eq!(result.duplicate, Some(1));
    assert_eq!(result.conflicts, [0, 2]);
}

#[test]
fn conflicts_need_an_actual_overlap() {
    let cases = [
        ("18:00", "19:00", false), // 바로 앞
        ("20:00", "21:00", false), // 바로 뒤
        ("18:00", "19:01", true),
        ("19:59", "21:00", true),
        ("19:20", "19:40", true),
        ("18:00", "22:00", true),
        ("19:00", "19:00", true), // 길이가 없는 일정
        ("20:00", "20:00", false),
    ];
    for (start, end, is_conflict) in cases {
        let events = [existing("다른 일정", at(start, end))];
        let result = check("저녁 약속", &at("19:00", "20:00"), &events);
        assert_eq!(!result.conflicts.is_empty(), is_conflict, "{start}~{end}");
        assert_eq!(result.duplicate, None);
    }
}

#[test]
fn conflicts_are_listed_in_start_order() {
    let events = [
        existing("나중", at("19:40", "20:30")),
        existing("먼저", at("18:30", "19:10")),
    ];
    let result = check("저녁 약속", &at("19:00", "20:00"), &events);
    assert_eq!(result.conflicts, [1, 0]);
}

#[test]
fn all_day_duplicates_need_the_same_start_day() {
    let events = [existing("워크숍", day("29", "29"))];
    let same_day = check("워크숍", &day("29", "30"), &events);
    assert_eq!(same_day.duplicate, Some(0));
    assert!(same_day.conflicts.is_empty());

    // 제목이 같아도 종일과 시간 일정은 중복이 아니라 충돌이다
    let timed = check("워크숍", &at("10:00", "18:00"), &events);
    assert_eq!((timed.duplicate, timed.conflicts), (None, vec![0]));
}

#[test]
fn all_day_events_conflict_on_every_day_they_cover() {
    let trip = || day("28", "30");
    let cases = [
        (day("27", "27"), trip(), false),
        (day("27", "28"), trip(), true),
        (day("29", "29"), trip(), true),
        (day("30", "31"), trip(), true),
        (day("31", "31"), trip(), false),
        (at("19:00", "20:00"), trip(), true),
        (at("19:00", "20:00"), day("28", "28"), false),
        (day("29", "29"), at("00:00", "00:00"), true),
        // 자정에 끝나면 다음 날은 차지하지 않는다
        (
            day("30", "30"),
            time("2026-10-29T22:00", "2026-10-30T00:00"),
            false,
        ),
        (
            day("30", "30"),
            time("2026-10-29T22:00", "2026-10-30T00:01"),
            true,
        ),
    ];
    for (draft, other, is_conflict) in cases {
        for (a, b) in [(&draft, &other), (&other, &draft)] {
            let result = check("약속", a, &[existing("출장", b.clone())]);
            assert_eq!(!result.conflicts.is_empty(), is_conflict, "{a:?} / {b:?}");
        }
    }
}

#[test]
fn holidays_and_birthdays_are_not_conflicts() {
    // (일정 제목, 캘린더 이름, 생일 캘린더, 읽기 전용, 충돌)
    let cases = [
        ("추석", "대한민국 공휴일", false, true, false),
        ("추석", "대한민국의 휴일", false, true, false),
        ("Chuseok", "Holidays in South Korea", false, true, false),
        ("Labor Day", "US Holidays", false, true, false),
        ("김철수", "연락처", true, true, false),
        ("김철수", "생일", false, true, false),
        ("Kim", "Birthdays", false, true, false),
        // 직접 적어 둔 생일
        ("엄마 생일", "개인", false, false, false),
        ("Mom's Birthday", "Home", false, false, false),
        ("엄마 생일 여행", "개인", false, false, true),
        // 직접 쓰는 캘린더는 이름이 비슷해도 공휴일이 아니다
        ("당직", "휴일", false, false, true),
        ("한국 : 일본", "축구 대표팀 일정", false, true, true),
        ("출장", "회사", false, false, true),
    ];
    for (title, name, is_birthdays, is_read_only, is_conflict) in cases {
        let calendar = SourceCalendar {
            name: name.to_string(),
            is_birthdays,
            is_read_only,
        };
        let all_day = ExistingEvent {
            calendar: calendar.clone(),
            ..existing(title, day("29", "29"))
        };
        for draft in [at("19:00", "20:00"), day("29", "29")] {
            let result = check("약속", &draft, std::slice::from_ref(&all_day));
            assert_eq!(!result.conflicts.is_empty(), is_conflict, "{title}/{name}");
        }
        // 시각이 있으면 공휴일이나 생일 표시가 아니라 실제 일정이다
        let timed = ExistingEvent {
            calendar,
            ..existing(title, at("19:00", "20:00"))
        };
        let result = check("약속", &at("19:00", "20:00"), &[timed]);
        assert_eq!(result.conflicts, [0], "{title}/{name}");
    }
}

fn kept(draft: &EventTime, stored: EventTime) -> Option<EventTime> {
    check_schedule("회의", draft, true, &[existing("회의", stored)])
        .unwrap()
        .kept_time
}

/// 업데이트하면 카드의 기본 종료가 아니라 유지한 길이로 저장된다.
#[test]
fn conflicts_cover_the_kept_length() {
    let cases = [
        (
            at("15:00", "16:00"),
            at("15:00", "18:00"),
            at("17:00", "17:30"),
        ),
        (day("28", "28"), day("28", "30"), day("30", "30")),
    ];
    for (draft, stored, other) in cases {
        let events = [existing("회의", stored), existing("면담", other)];
        let kept = check_schedule("회의", &draft, true, &events).unwrap();
        assert_eq!((kept.duplicate, kept.conflicts), (Some(0), vec![1]));
        let given = check_schedule("회의", &draft, false, &events).unwrap();
        assert_eq!((given.kept_time, given.conflicts), (None, vec![]));
    }
}

#[test]
fn keep_length_moves_the_end_with_the_new_start() {
    let cases = [
        (
            at("19:10", "20:10"),
            at("19:00", "21:00"),
            at("19:10", "21:10"),
        ),
        (
            at("19:00", "20:00"),
            at("19:00", "19:30"),
            at("19:00", "19:30"),
        ),
        (
            at("19:00", "20:00"),
            at("19:00", "19:00"),
            at("19:00", "19:00"),
        ),
        (day("29", "29"), day("29", "31"), day("29", "31")),
    ];
    for (draft, stored, expected) in cases {
        assert_eq!(kept(&draft, stored.clone()), Some(expected), "{stored:?}");
    }
}

/// 서머타임이 끝나는 밤을 지나도 실제 길이가 유지된다.
#[test]
fn keep_length_uses_elapsed_time_across_dst() {
    let zoned = |start: &str, end: &str| {
        EventTime::from_local(start, end, false, "America/New_York").unwrap()
    };
    let stored = zoned("2026-10-31T23:00", "2026-11-01T03:00"); // 5시간
    let draft = zoned("2026-10-31T23:10", "2026-11-01T00:10");
    let expected = zoned("2026-10-31T23:10", "2026-11-01T03:10");
    assert_eq!(kept(&draft, stored.clone()), Some(expected));
}

#[test]
fn times_in_different_zones_are_compared_as_instants() {
    let utc = EventTime::from_local("2026-10-29T10:00", "2026-10-29T11:00", false, "UTC").unwrap();
    let events = [existing("Sync", utc)];
    let result = check("sync", &at("19:00", "20:00"), &events);
    assert_eq!(result.duplicate, Some(0));
}

#[test]
fn malformed_local_times_are_rejected() {
    let cases = [
        ("2026-10-29", "2026-10-29", false, SEOUL),
        ("2026-10-29T19:00", "2026-10-29T20:00", true, SEOUL),
        ("2026-10-29T19:00", "2026-10-29T20:00", false, "Mars/Base"),
        ("2026-13-01", "2026-13-01", true, SEOUL),
        // 끝이 시작보다 앞선다
        ("2026-10-29T19:00", "2026-10-29T18:00", false, SEOUL),
        // 서머타임으로 없는 시각
        (
            "2026-03-08T02:30",
            "2026-03-08T03:30",
            false,
            "America/New_York",
        ),
    ];
    for (start, end, is_all_day, tz) in cases {
        let result = EventTime::from_local(start, end, is_all_day, tz);
        assert!(result.is_err(), "{start} {end} {is_all_day} {tz}");
    }
}

/// 서머타임이 끝나는 날에는 01시대가 두 번 있어 01:50에 시작해 01:10에 끝날 수 있다.
#[test]
fn end_in_the_repeated_hour_uses_the_later_instant() {
    let time = EventTime::from_local(
        "2026-11-01T01:50",
        "2026-11-01T01:10",
        false,
        "America/New_York",
    )
    .unwrap();
    let EventTime::Timed { start, end, .. } = time else {
        panic!("종일이 아니어야 함");
    };
    assert_eq!((end - start).num_minutes(), 20);
}
