//! 카드와 기존 일정의 중복·충돌 판정. 규칙은 `c2c-core`에 있다 (PRD 4.3·4.4, ADR 0007).

use c2c_core::calendar::{EventTime, EventTimeError};
use c2c_core::schedule::{self, ExistingEvent, SourceCalendar};

use super::drafts::local_range;

/// 등록할 일정. 시각 표기는 `DraftCard`와 같다.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ScheduleDraft {
    pub title: String,
    pub start: String,
    /// 종일이면 마지막 날(포함).
    pub end: String,
    pub all_day: bool,
    /// `DraftCard::is_end_default`.
    pub is_end_default: bool,
}

/// 캘린더에 있는 일정. 시각 표기는 `DraftCard`와 같다.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ScheduleSlot {
    pub title: String,
    pub start: String,
    /// 종일이면 마지막 날(포함).
    pub end: String,
    pub all_day: bool,
    pub calendar_name: String,
    pub is_birthday_calendar: bool,
    pub is_read_only: bool,
}

/// 값은 넘긴 기존 일정 목록의 인덱스다.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ScheduleMatches {
    pub duplicate: Option<i32>,
    /// `duplicate`를 업데이트할 때 카드의 종료 대신 쓸 값. 원문에 종료가 없어 기존 길이를 유지할
    /// 때만 있다.
    pub kept_end: Option<String>,
    pub conflicts: Vec<i32>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ScheduleFailure {
    pub detail: String,
}

impl From<EventTimeError> for ScheduleFailure {
    fn from(error: EventTimeError) -> Self {
        Self {
            detail: error.to_string(),
        }
    }
}

/// 모든 시각은 `time_zone`(IANA 이름) 기준 로컬 시각이다.
#[flutter_rust_bridge::frb(sync)]
pub fn match_schedule(
    draft: ScheduleDraft,
    existing: Vec<ScheduleSlot>,
    time_zone: String,
) -> Result<ScheduleMatches, ScheduleFailure> {
    let time = EventTime::from_local(&draft.start, &draft.end, draft.all_day, &time_zone)?;
    let existing = existing
        .into_iter()
        .map(|slot| {
            Ok(ExistingEvent {
                time: EventTime::from_local(&slot.start, &slot.end, slot.all_day, &time_zone)?,
                title: slot.title,
                calendar: SourceCalendar {
                    name: slot.calendar_name,
                    is_birthdays: slot.is_birthday_calendar,
                    is_read_only: slot.is_read_only,
                },
            })
        })
        .collect::<Result<Vec<_>, EventTimeError>>()?;
    let check = schedule::check_schedule(&draft.title, &time, draft.is_end_default, &existing)?;
    Ok(ScheduleMatches {
        kept_end: check.kept_time.map(|kept| local_range(&kept).1),
        duplicate: check.duplicate.map(to_index),
        conflicts: check.conflicts.into_iter().map(to_index).collect(),
    })
}

fn to_index(index: usize) -> i32 {
    i32::try_from(index).expect("하루치 일정 수는 i32를 넘지 않음")
}
