//! 반복 규칙 (PRD 5.1). 모델이 낸 RFC 5545 RRULE 문자열을 캘린더 어댑터가 쓸 구조로 읽는다.
//!
//! 매일·매주(요일)·매월·매년, 간격, 횟수만 지원한다. 그 밖의 항목이 하나라도 있으면 규칙 전체를
//! 거부한다. 일부만 반영하면 사용자가 받은 것과 다른 일정이 등록되기 때문이다. `UNTIL`은 모델이
//! 계산한 날짜라서 받지 않는다 (CLAUDE.md 규칙 2). 규칙은 ADR 0006.

use std::str::FromStr;

use thiserror::Error;

use crate::schema::IsoWeekday;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Frequency {
    Daily,
    Weekly,
    Monthly,
    Yearly,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Recurrence {
    pub frequency: Frequency,
    /// 1이면 매주, 2면 2주마다.
    pub interval: u32,
    /// 매주 반복의 요일. 비어 있으면 시작일의 요일을 따른다.
    pub weekdays: Vec<IsoWeekday>,
    /// 총 횟수. 없으면 끝없이 반복한다.
    pub count: Option<u32>,
}

#[derive(Debug, Clone, PartialEq, Eq, Error)]
#[error("지원하지 않는 반복 규칙: {0}")]
pub struct RecurrenceError(String);

impl FromStr for Recurrence {
    type Err = RecurrenceError;

    fn from_str(input: &str) -> Result<Self, Self::Err> {
        let rule = input.trim().to_ascii_uppercase();
        let rule = rule.strip_prefix("RRULE:").unwrap_or(&rule);
        let (mut frequency, mut interval, mut weekdays, mut count) = (None, None, None, None);

        for part in rule.split(';').filter(|p| !p.is_empty()) {
            let unsupported = || RecurrenceError(part.to_string());
            let (key, value) = part.split_once('=').ok_or_else(unsupported)?;
            let is_repeated = match key {
                "FREQ" => frequency
                    .replace(parse_frequency(value).ok_or_else(unsupported)?)
                    .is_some(),
                "INTERVAL" => interval
                    .replace(parse_positive(value).ok_or_else(unsupported)?)
                    .is_some(),
                "COUNT" => count
                    .replace(parse_positive(value).ok_or_else(unsupported)?)
                    .is_some(),
                "BYDAY" => weekdays
                    .replace(parse_weekdays(value).ok_or_else(unsupported)?)
                    .is_some(),
                _ => return Err(unsupported()),
            };
            if is_repeated {
                return Err(unsupported());
            }
        }

        let frequency = frequency.ok_or_else(|| RecurrenceError("FREQ 없음".to_string()))?;
        if weekdays.is_some() && frequency != Frequency::Weekly {
            return Err(RecurrenceError("매주가 아닌 반복의 BYDAY".to_string()));
        }
        Ok(Self {
            frequency,
            interval: interval.unwrap_or(1),
            weekdays: weekdays.unwrap_or_default(),
            count,
        })
    }
}

fn parse_frequency(value: &str) -> Option<Frequency> {
    match value {
        "DAILY" => Some(Frequency::Daily),
        "WEEKLY" => Some(Frequency::Weekly),
        "MONTHLY" => Some(Frequency::Monthly),
        "YEARLY" => Some(Frequency::Yearly),
        _ => None,
    }
}

fn parse_positive(value: &str) -> Option<u32> {
    value.parse().ok().filter(|n| *n > 0)
}

fn parse_weekdays(value: &str) -> Option<Vec<IsoWeekday>> {
    const CODES: [&str; 7] = ["MO", "TU", "WE", "TH", "FR", "SA", "SU"];
    value
        .split(',')
        .map(|code| {
            let index = CODES.iter().position(|c| *c == code)?;
            IsoWeekday::try_from(u8::try_from(index + 1).ok()?).ok()
        })
        .collect()
}
