//! 조립된 일정 초안을 검토 카드로 옮긴다. 날짜 확정은 `c2c-core`가 한다 (PRD 5.3).

use c2c_core::assemble::{AssembleError, EventDraft, assemble};
use c2c_core::calendar::EventTime;
use c2c_core::context::ParseContext;
use c2c_core::holidays::HolidayTable;
use c2c_core::recurrence::{Frequency, Recurrence};
use c2c_core::schema::ExtractionResult;

/// 검토 카드 한 장. 시각은 사용자 시간대의 로컬 시각이다.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DraftCard {
    pub title: Option<String>,
    /// 종일이면 `YYYY-MM-DD`, 아니면 `YYYY-MM-DDTHH:MM`.
    pub start: String,
    /// 종일이면 마지막 날(포함).
    pub end: String,
    /// 원문에 쓸 수 있는 종료가 없어 `end`를 기본값으로 채웠다.
    pub is_end_default: bool,
    pub all_day: bool,
    /// `start`·`end`의 IANA 시간대.
    pub time_zone: String,
    pub location: Option<String>,
    pub recurrence: Option<CardRecurrence>,
    /// 원문에 반복이 있지만 지원하지 않는 규칙이다. 카드에서 한 번만 등록된다고 알린다.
    pub is_recurrence_unsupported: bool,
    /// 사용자가 확인해야 할 필드 이름.
    pub ambiguous_fields: Vec<String>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CardFrequency {
    Daily,
    Weekly,
    Monthly,
    Yearly,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CardRecurrence {
    pub frequency: CardFrequency,
    pub interval: i32,
    /// ISO 요일 번호. 1=월 … 7=일.
    pub weekdays: Vec<i32>,
    pub count: Option<i32>,
}

/// 한 메시지의 조립 결과. 한 건이 실패해도 나머지 카드는 보여 준다 (ADR 0003 1절).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DraftBuild {
    pub cards: Vec<DraftCard>,
    pub errors: Vec<String>,
}

pub(crate) fn build_drafts(extraction: &ExtractionResult, context: &ParseContext) -> DraftBuild {
    let results = assemble(extraction, context, &HolidayTable::bundled());
    let errors = results
        .iter()
        .filter_map(|r| r.as_ref().err().map(AssembleError::to_string))
        .collect();
    let cards = results
        .into_iter()
        .flatten()
        .map(|draft| to_card(draft, &context.time_zone))
        .collect();
    DraftBuild { cards, errors }
}

/// 카드에 쓰는 시작·종료 표기.
pub(crate) fn local_range(time: &EventTime) -> (String, String) {
    match time {
        EventTime::AllDay { start, end } => (start.to_string(), end.to_string()),
        EventTime::Timed { start, end, .. } => (
            start.format("%Y-%m-%dT%H:%M").to_string(),
            end.format("%Y-%m-%dT%H:%M").to_string(),
        ),
    }
}

fn to_card(draft: EventDraft, time_zone: &str) -> DraftCard {
    let (start, end) = local_range(&draft.time);
    let all_day = matches!(draft.time, EventTime::AllDay { .. });
    let rule = draft.recurrence.filter(|r| !r.trim().is_empty());
    let recurrence = rule
        .as_ref()
        .and_then(|r| r.parse().ok())
        .and_then(to_card_recurrence);
    DraftCard {
        title: draft.title,
        start,
        end,
        is_end_default: draft.is_end_default,
        all_day,
        time_zone: time_zone.to_string(),
        location: draft.location,
        is_recurrence_unsupported: rule.is_some() && recurrence.is_none(),
        recurrence,
        ambiguous_fields: draft.ambiguities.into_iter().map(|a| a.field).collect(),
    }
}

fn to_card_recurrence(rule: Recurrence) -> Option<CardRecurrence> {
    Some(CardRecurrence {
        frequency: match rule.frequency {
            Frequency::Daily => CardFrequency::Daily,
            Frequency::Weekly => CardFrequency::Weekly,
            Frequency::Monthly => CardFrequency::Monthly,
            Frequency::Yearly => CardFrequency::Yearly,
        },
        interval: i32::try_from(rule.interval).ok()?,
        weekdays: rule
            .weekdays
            .iter()
            .map(|d| i32::from(d.number()))
            .collect(),
        count: rule.count.map(i32::try_from).transpose().ok()?,
    })
}

#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    // setup_default_user_utils는 trace 로거를 켜서 LLM 응답 본문이 시스템 로그에 남는다 (PRD 9절)
    flutter_rust_bridge::setup_backtrace();
}
