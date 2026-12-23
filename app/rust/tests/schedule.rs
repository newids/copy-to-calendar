use c2c_bridge::api::schedule::{ScheduleDraft, ScheduleMatches, ScheduleSlot, match_schedule};

fn slot(title: &str, start: &str, end: &str) -> ScheduleSlot {
    ScheduleSlot {
        title: title.to_string(),
        start: start.to_string(),
        end: end.to_string(),
        all_day: !start.contains('T'),
        calendar_name: "개인".to_string(),
        is_birthday_calendar: false,
        is_read_only: false,
    }
}

fn draft(title: &str, start: &str, end: &str, is_end_default: bool) -> ScheduleDraft {
    ScheduleDraft {
        title: title.to_string(),
        start: start.to_string(),
        end: end.to_string(),
        all_day: !start.contains('T'),
        is_end_default,
    }
}

#[test]
fn returns_indexes_into_the_given_list() {
    let matches = match_schedule(
        draft("저녁 약속", "2026-10-29T19:00", "2026-10-29T20:00", false),
        vec![
            ScheduleSlot {
                calendar_name: "대한민국 공휴일".to_string(),
                is_read_only: true,
                ..slot("공휴일", "2026-10-29", "2026-10-29")
            },
            slot("회식", "2026-10-29T18:00", "2026-10-29T19:30"),
            slot("저녁약속", "2026-10-29T19:10", "2026-10-29T21:00"),
        ],
        "Asia/Seoul".to_string(),
    );
    assert_eq!(
        matches,
        Ok(ScheduleMatches {
            duplicate: Some(2),
            kept_end: None,
            conflicts: vec![1],
        })
    );
}

#[test]
fn unreadable_times_fail_instead_of_reporting_no_conflict() {
    let draft = draft("회의", "2026-10-29T19:00", "2026-10-29T20:00", false);
    let broken = slot("회의", "2026-10-29T7PM", "2026-10-29T20:00");
    let seoul = "Asia/Seoul".to_string();
    assert!(match_schedule(draft.clone(), vec![broken], seoul).is_err());
    assert!(match_schedule(draft, Vec::new(), "Mars/Base".to_string()).is_err());
}

#[test]
fn keeps_the_existing_length_when_the_message_has_no_end() {
    let kept_end = |draft, stored| {
        match_schedule(draft, vec![stored], "Asia/Seoul".to_string())
            .unwrap()
            .kept_end
    };
    let stored = || slot("회의", "2026-10-29T19:00", "2026-10-29T21:00");
    let timed = |is_default| draft("회의", "2026-10-29T19:10", "2026-10-29T20:10", is_default);
    assert_eq!(
        kept_end(timed(true), stored()).as_deref(),
        Some("2026-10-29T21:10")
    );
    assert_eq!(kept_end(timed(false), stored()), None);

    let all_day = draft("출장", "2026-10-29", "2026-10-29", true);
    let trip = slot("출장", "2026-10-29", "2026-10-31");
    assert_eq!(kept_end(all_day, trip).as_deref(), Some("2026-10-31"));

    // 중복이 아니면 유지할 길이도 없다
    let other = slot("다른 일정", "2026-10-29T19:00", "2026-10-29T21:00");
    assert_eq!(kept_end(timed(true), other), None);
}
