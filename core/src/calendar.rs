//! 캘린더에 쓰는 확정된 일정과 식별자 (PRD 7절).
//!
//! [`crate::schema::Event`]는 LLM이 낸 중간 표현이고, [`CalendarEvent`]는 후처리와 사용자 확인을
//! 거친 최종값이다.

use chrono::{DateTime, FixedOffset, NaiveDate, NaiveDateTime, TimeZone};
use chrono_tz::Tz;
use serde::{Deserialize, Serialize};
use thiserror::Error;

#[derive(Debug, Clone, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct CalendarId(pub String);

#[derive(Debug, Clone, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct EventId(pub String);

/// 캘린더에 있는 이벤트를 가리키는 참조. Google API는 수정·삭제에 캘린더 ID가 함께 필요하다.
#[derive(Debug, Clone, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct EventRef {
    pub calendar: CalendarId,
    pub event: EventId,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Calendar {
    pub id: CalendarId,
    pub name: String,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct CalendarEvent {
    pub title: String,
    pub time: EventTime,
    pub location: Option<String>,
    pub attendees: Vec<String>,
    /// RFC 5545 RRULE 문자열.
    pub recurrence: Option<String>,
    /// 원문 포함 여부는 사용자 옵션 (PRD 4.3).
    pub notes: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub enum EventTime {
    /// 종일 일정. `end`는 마지막 날(포함). 배타적 종료일이 필요한 API는 어댑터가 변환한다.
    AllDay { start: NaiveDate, end: NaiveDate },
    /// `time_zone`은 IANA 이름. 반복 일정 전개와 Google API `timeZone`에 쓴다.
    Timed {
        start: DateTime<FixedOffset>,
        end: DateTime<FixedOffset>,
        time_zone: String,
    },
}

#[derive(Debug, Clone, PartialEq, Eq, Error)]
pub enum EventTimeError {
    #[error("날짜·시각 형식이 아님: {0}")]
    Format(String),
    #[error("알 수 없는 시간대: {0}")]
    TimeZone(String),
    /// 서머타임 시작으로 존재하지 않는 로컬 시각.
    #[error("존재하지 않는 로컬 시각: {0}")]
    NonexistentLocalTime(NaiveDateTime),
    #[error("종료가 시작보다 앞섬")]
    EndBeforeStart,
}

impl EventTime {
    /// 검토 카드와 플랫폼 플러그인이 쓰는 로컬 표기를 읽는다. 종일이면 `YYYY-MM-DD`,
    /// 아니면 `time_zone` 기준 `YYYY-MM-DDTHH:MM`.
    pub fn from_local(
        start: &str,
        end: &str,
        is_all_day: bool,
        time_zone: &str,
    ) -> Result<Self, EventTimeError> {
        let (time, is_ordered) = if is_all_day {
            let (start, end) = (parse_date(start)?, parse_date(end)?);
            (Self::AllDay { start, end }, start <= end)
        } else {
            let tz: Tz = time_zone
                .parse()
                .map_err(|_| EventTimeError::TimeZone(time_zone.to_string()))?;
            let start = localize(tz, parse_minute(start)?)?;
            let end = parse_minute(end)?;
            // 서머타임이 끝나며 두 번 있는 시각이면 시작 뒤에 오는 쪽을 쓴다
            let end = match tz.from_local_datetime(&end).latest() {
                Some(later) if localize(tz, end)? < start => later.fixed_offset(),
                _ => localize(tz, end)?,
            };
            let time_zone = time_zone.to_string();
            let time = Self::Timed {
                start,
                end,
                time_zone,
            };
            (time, start <= end)
        };
        is_ordered
            .then_some(time)
            .ok_or(EventTimeError::EndBeforeStart)
    }
}

fn parse_date(text: &str) -> Result<NaiveDate, EventTimeError> {
    NaiveDate::parse_from_str(text, "%Y-%m-%d")
        .map_err(|_| EventTimeError::Format(text.to_string()))
}

fn parse_minute(text: &str) -> Result<NaiveDateTime, EventTimeError> {
    NaiveDateTime::parse_from_str(text, "%Y-%m-%dT%H:%M")
        .map_err(|_| EventTimeError::Format(text.to_string()))
}

/// 서머타임으로 같은 로컬 시각이 두 번 있으면 이른 쪽을 쓴다.
pub(crate) fn localize(
    tz: Tz,
    local: NaiveDateTime,
) -> Result<DateTime<FixedOffset>, EventTimeError> {
    tz.from_local_datetime(&local)
        .earliest()
        .map(|dt| dt.fixed_offset())
        .ok_or(EventTimeError::NonexistentLocalTime(local))
}

/// 캘린더에서 조회한 기존 이벤트 (중복·충돌 판정 결과).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct StoredEvent {
    pub reference: EventRef,
    pub event: CalendarEvent,
}
