//! 등록할 일정과 기존 일정의 중복·충돌 판정 (PRD 4.3·4.4). 규칙은 ADR 0007.
//!
//! 기존 일정 조회는 플랫폼 어댑터가 하고, 여기서는 넘겨받은 목록만 본다.

use chrono::{DateTime, FixedOffset, NaiveDate, NaiveDateTime, NaiveTime, TimeDelta};
use chrono_tz::Tz;
use unicode_normalization::UnicodeNormalization;

use crate::calendar::{EventTime, EventTimeError};

/// 시작 시각이 이만큼 이내로 다르면 같은 일정으로 본다 (PRD 4.4).
const DUPLICATE_START_TOLERANCE: TimeDelta = TimeDelta::minutes(15);

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ExistingEvent {
    pub title: String,
    pub time: EventTime,
    pub calendar: SourceCalendar,
}

/// 기존 일정이 들어 있는 캘린더. 공휴일·생일을 가려내는 데 쓴다.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SourceCalendar {
    pub name: String,
    /// 플랫폼이 연락처로 만든 생일 캘린더.
    pub is_birthdays: bool,
    pub is_read_only: bool,
}

impl ExistingEvent {
    /// 겹치면 충돌로 알릴 일정인지. 종일로 넣은 공휴일과 생일만 뺀다.
    fn can_conflict(&self) -> bool {
        let is_all_day = matches!(self.time, EventTime::AllDay { .. });
        !(is_all_day && self.is_holiday_or_birthday())
    }

    /// 공휴일 여부를 알려 주는 플랫폼 API가 없어 읽기 전용 캘린더의 이름으로 판단한다.
    fn is_holiday_or_birthday(&self) -> bool {
        let calendar = normalized(&self.calendar.name);
        let calendar = calendar.trim();
        let is_observance_calendar = self.calendar.is_read_only
            && (calendar.ends_with("휴일")
                || calendar.contains("holidays")
                || calendar.ends_with("생일")
                || calendar.ends_with("birthdays"));
        let title = normalized(&self.title);
        let title = title.trim();
        self.calendar.is_birthdays
            || is_observance_calendar
            || title.ends_with("생일")
            || title.ends_with("birthday")
    }
}

/// 값은 넘겨받은 기존 일정 목록의 인덱스다.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct ScheduleCheck {
    /// 제목이 같고 시작이 가장 가까운 일정.
    pub duplicate: Option<usize>,
    /// `duplicate`를 업데이트할 때 쓸 시간. 원문에 종료가 없어 기존 길이를 유지할 때만 있다.
    pub kept_time: Option<EventTime>,
    /// 시간이 겹치는 일정. 시작 순서이고, 중복으로 판정한 일정은 뺀다.
    pub conflicts: Vec<usize>,
}

/// `is_end_default`는 [`crate::assemble::EventDraft::is_end_default`].
pub fn check_schedule(
    title: &str,
    time: &EventTime,
    is_end_default: bool,
    existing: &[ExistingEvent],
) -> Result<ScheduleCheck, EventTimeError> {
    let title = comparable_title(title);
    let duplicate = existing
        .iter()
        .enumerate()
        .filter(|(_, event)| !title.is_empty() && title == comparable_title(&event.title))
        .filter_map(|(index, event)| Some((index, duplicate_gap(time, &event.time)?)))
        .min_by_key(|(_, gap)| *gap)
        .map(|(index, _)| index);
    let kept_time = duplicate
        .filter(|_| is_end_default)
        .map(|index| keep_length(time, &existing[index].time))
        .transpose()?;

    // 업데이트하면 `kept_time`, 새로 등록하면 `time`으로 저장되므로 어느 쪽과 겹쳐도 알린다
    let is_overlapping = |other: &EventTime| {
        overlaps(time, other) || kept_time.as_ref().is_some_and(|kept| overlaps(kept, other))
    };
    let mut overlapping: Vec<(NaiveDateTime, usize)> = existing
        .iter()
        .enumerate()
        .filter(|(index, event)| {
            Some(*index) != duplicate && event.can_conflict() && is_overlapping(&event.time)
        })
        .map(|(index, event)| (local_start(&event.time), index))
        .collect();
    overlapping.sort();

    Ok(ScheduleCheck {
        duplicate,
        kept_time,
        conflicts: overlapping.into_iter().map(|(_, index)| index).collect(),
    })
}

/// 기존 일정의 길이를 유지한 채 `time`의 시작으로 옮긴 시간. 원문에 종료가 없을 때 업데이트에 쓴다.
/// 종일과 시간 일정은 서로 중복이 아니므로, 종류가 다르면 `time`을 그대로 돌려준다.
fn keep_length(time: &EventTime, existing: &EventTime) -> Result<EventTime, EventTimeError> {
    Ok(match (time, existing) {
        (
            EventTime::Timed {
                start, time_zone, ..
            },
            EventTime::Timed {
                start: old_start,
                end: old_end,
                ..
            },
        ) => {
            let tz: Tz = time_zone
                .parse()
                .map_err(|_| EventTimeError::TimeZone(time_zone.clone()))?;
            let end = *start + (*old_end - *old_start);
            EventTime::Timed {
                start: *start,
                end: end.with_timezone(&tz).fixed_offset(),
                time_zone: time_zone.clone(),
            }
        }
        (
            EventTime::AllDay { start, .. },
            EventTime::AllDay {
                start: old_start,
                end: old_end,
            },
        ) => EventTime::AllDay {
            start: *start,
            end: *start + (*old_end - *old_start),
        },
        _ => time.clone(),
    })
}

fn normalized(text: &str) -> String {
    text.nfkc().collect::<String>().to_lowercase()
}

/// 띄어쓰기·문장 부호·대소문자 차이를 무시한다. 기호뿐인 제목은 기호를 그대로 비교한다.
fn comparable_title(title: &str) -> String {
    let normalized = normalized(title);
    let letters: String = normalized.chars().filter(|c| c.is_alphanumeric()).collect();
    if letters.is_empty() {
        normalized.split_whitespace().collect()
    } else {
        letters
    }
}

/// 중복으로 볼 만큼 시작이 가까우면 그 차이.
fn duplicate_gap(time: &EventTime, existing: &EventTime) -> Option<TimeDelta> {
    match (time, existing) {
        (EventTime::Timed { start: a, .. }, EventTime::Timed { start: b, .. }) => {
            Some((*a - *b).abs()).filter(|gap| *gap <= DUPLICATE_START_TOLERANCE)
        }
        (EventTime::AllDay { start: a, .. }, EventTime::AllDay { start: b, .. }) => {
            (a == b).then(TimeDelta::zero)
        }
        _ => None,
    }
}

/// 둘 다 시각이 있으면 시각으로, 한쪽이라도 종일이면 날짜로 비교한다.
fn overlaps(a: &EventTime, b: &EventTime) -> bool {
    if let (
        EventTime::Timed { start, end, .. },
        EventTime::Timed {
            start: other_start,
            end: other_end,
            ..
        },
    ) = (a, b)
    {
        return *other_start < occupied_end(*start, *end)
            && *start < occupied_end(*other_start, *other_end);
    }
    let ((first, last), (other_first, other_last)) = (days(a), days(b));
    first <= other_last && other_first <= last
}

/// 일정이 걸친 첫날과 마지막 날. 자정에 끝나는 일정은 그다음 날을 차지하지 않는다.
fn days(time: &EventTime) -> (NaiveDate, NaiveDate) {
    match time {
        EventTime::AllDay { start, end } => (*start, *end),
        EventTime::Timed { start, end, .. } => {
            let last_moment = occupied_end(*start, *end) - TimeDelta::nanoseconds(1);
            (start.date_naive(), last_moment.date_naive())
        }
    }
}

/// 정렬용 시작 시각. 종일 일정은 그날의 맨 앞에 온다.
fn local_start(time: &EventTime) -> NaiveDateTime {
    match time {
        EventTime::AllDay { start, .. } => start.and_time(NaiveTime::MIN),
        EventTime::Timed { start, .. } => start.naive_local(),
    }
}

/// 길이가 없는 일정도 그 시각을 차지하는 것으로 본다.
fn occupied_end(start: DateTime<FixedOffset>, end: DateTime<FixedOffset>) -> DateTime<FixedOffset> {
    end.max(start + TimeDelta::minutes(1))
}
