//! 이벤트 조립 (PRD 4.2·4.3·5.1·5.4). LLM 추출 결과를 검토 카드에 올릴 일정 초안으로 만든다.
//!
//! 날짜·시각은 [`Resolver`]로 확정하고, 종료 기본값·종일 판정·시간대·복수 후보 플래그를 여기서
//! 붙인다. 초안은 캘린더에 쓰지 않는다 — 등록은 사용자가 카드에서 확인한 뒤에만 한다 (PRD 2절).
//! 규칙은 ADR 0003.

use chrono::{DateTime, Datelike, FixedOffset, NaiveDateTime, NaiveTime, TimeDelta};
use chrono_tz::Tz;
use thiserror::Error;

use crate::calendar::{self, EventTime};
use crate::context::ParseContext;
use crate::holidays::HolidayTable;
use crate::recurrence::Recurrence;
use crate::relative::{ResolveError, Resolved, Resolver};
use crate::schema::{Ambiguity, AmbiguityReason, Event, ExtractionResult};

/// 검토 카드 한 장에 해당하는 일정 초안.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct EventDraft {
    /// 없으면 카드에서 입력받는다.
    pub title: Option<String>,
    pub time: EventTime,
    /// 원문에 쓸 수 있는 종료가 없어 `time`의 종료를 기본값으로 채웠다.
    pub is_end_default: bool,
    pub location: Option<String>,
    pub attendees: Vec<String>,
    pub recurrence: Option<String>,
    pub notes: Option<String>,
    /// 모델이 낸 플래그와 후처리가 세운 플래그를 합친 것.
    pub ambiguities: Vec<Ambiguity>,
    pub candidate_group: Option<u32>,
}

#[derive(Debug, Clone, PartialEq, Eq, Error)]
pub enum AssembleError {
    #[error("{field}: {source}")]
    Resolve {
        field: &'static str,
        source: ResolveError,
    },
    #[error("알 수 없는 시간대: {0}")]
    TimeZone(String),
    /// 서머타임 시작으로 존재하지 않는 로컬 시각.
    #[error("존재하지 않는 로컬 시각: {0}")]
    NonexistentLocalTime(NaiveDateTime),
}

/// 모델이 아니라 후처리 코드가 판단하는 플래그 (ADR 0001 7절). 모델이 내도 버린다.
const CODE_OWNED: [AmbiguityReason; 3] = [
    AmbiguityReason::YearMissing,
    AmbiguityReason::MultipleCandidates,
    AmbiguityReason::ExplicitRelativeMismatch,
];

/// 추출 결과 전체를 조립한다. 이벤트마다 결과를 따로 내므로, 한 건이 실패해도 나머지 카드는 보여 줄 수 있다.
pub fn assemble(
    result: &ExtractionResult,
    context: &ParseContext,
    holidays: &HolidayTable,
) -> Vec<Result<EventDraft, AssembleError>> {
    if result.no_event_found {
        return Vec::new();
    }
    let resolver = Resolver::new(context, holidays);
    let mut drafts: Vec<_> = result
        .events
        .iter()
        .map(|event| assemble_event(event, context, &resolver))
        .collect();
    flag_candidates(&mut drafts);
    drafts
}

fn assemble_event(
    event: &Event,
    context: &ParseContext,
    resolver: &Resolver,
) -> Result<EventDraft, AssembleError> {
    let start =
        resolver
            .resolve(&event.start, "start")
            .map_err(|source| AssembleError::Resolve {
                field: "start",
                source,
            })?;
    let end = event
        .end
        .as_ref()
        .map(|end| resolver.resolve_end(end, &start, "end"))
        .transpose()
        .map_err(|source| AssembleError::Resolve {
            field: "end",
            source,
        })?;

    let mut ambiguities: Vec<Ambiguity> = event
        .ambiguities
        .iter()
        .filter(|a| !CODE_OWNED.contains(&a.reason))
        .cloned()
        .collect();
    ambiguities.extend(start.ambiguities.iter().cloned());
    if let Some(end) = &end {
        ambiguities.extend(end.ambiguities.iter().cloned());
    }

    let (time, is_end_default) = if event.all_day || start.time.is_none() {
        all_day(&start, end.as_ref())
    } else {
        timed(&start, end.as_ref(), context, &mut ambiguities)?
    };
    let time = align_to_recurrence(time, event.recurrence.as_deref())?;

    Ok(EventDraft {
        title: event.title.clone(),
        time,
        is_end_default,
        location: event.location.clone(),
        attendees: event.attendees.clone(),
        recurrence: event.recurrence.clone(),
        notes: event.notes.clone(),
        ambiguities,
        candidate_group: event.candidate_group,
    })
}

/// 종일 일정. 종료일은 마지막 날(포함)이고, 없거나 시작보다 앞서면 시작일과 같다.
/// 두 번째 값은 [`EventDraft::is_end_default`].
fn all_day(start: &Resolved, end: Option<&Resolved>) -> (EventTime, bool) {
    let end = end.map(|e| e.date).filter(|d| *d >= start.date);
    let time = EventTime::AllDay {
        start: start.date,
        end: end.unwrap_or(start.date),
    };
    (time, end.is_none())
}

/// 두 번째 값은 [`EventDraft::is_end_default`].
fn timed(
    start: &Resolved,
    end: Option<&Resolved>,
    context: &ParseContext,
    ambiguities: &mut Vec<Ambiguity>,
) -> Result<(EventTime, bool), AssembleError> {
    let start_at = start
        .date
        .and_time(start.time.expect("종일이 아닌 경우만 호출"));
    let default_end = start_at + TimeDelta::minutes(i64::from(context.defaults.duration_minutes));

    let given_end = match end {
        // 종료 시각이 없으면 기본 길이 (PRD 4.2)
        None => None,
        Some(e) => match e.time.map(|t| e.date.and_time(t)) {
            Some(at) if at > start_at => Some(at),
            // "23:00~01:00"처럼 같은 날짜로 적힌 자정 넘는 종료. 12시간 이내일 때만
            Some(at)
                if e.date == start.date
                    && at + TimeDelta::days(1) - start_at <= TimeDelta::hours(12) =>
            {
                Some(at + TimeDelta::days(1))
            }
            // 시각이 없거나 시작보다 앞서는 종료: 기본 길이로 두고 기간 불명 플래그
            _ => {
                ambiguities.push(Ambiguity {
                    field: "end".to_string(),
                    reason: AmbiguityReason::DurationUnknown,
                    alternatives: vec![format_local(
                        e.date.and_time(e.time.unwrap_or(NaiveTime::MIN)),
                        e.time.is_some(),
                    )],
                });
                None
            }
        },
    };
    let end_at = given_end.unwrap_or(default_end);

    let tz: Tz = context
        .time_zone
        .parse()
        .map_err(|_| AssembleError::TimeZone(context.time_zone.clone()))?;
    let time = EventTime::Timed {
        start: localize(tz, start_at)?,
        end: localize(tz, end_at)?,
        time_zone: context.time_zone.clone(),
    };
    Ok((time, given_end.is_none()))
}

/// 매주 반복의 시작일이 반복 요일이 아니면 그 뒤 첫 반복 요일로 옮긴다. 옮기지 않으면 "매주 수"
/// 일정이 월요일에도 한 번 등록될 수 있다. 읽을 수 없는 규칙은 어댑터가 처리하므로 그대로 둔다.
fn align_to_recurrence(time: EventTime, rule: Option<&str>) -> Result<EventTime, AssembleError> {
    let Some(rule) = rule.and_then(|r| r.parse::<Recurrence>().ok()) else {
        return Ok(time);
    };
    let first = match &time {
        EventTime::AllDay { start, .. } => *start,
        EventTime::Timed { start, .. } => start.date_naive(),
    };
    let shift = (0..7).map(TimeDelta::days).find(|days| {
        let weekday = (first + *days).weekday();
        rule.weekdays.iter().any(|d| d.to_chrono() == weekday)
    });
    let Some(shift) = shift.filter(|days| !days.is_zero()) else {
        return Ok(time);
    };
    Ok(match time {
        EventTime::AllDay { start, end } => EventTime::AllDay {
            start: start + shift,
            end: end + shift,
        },
        EventTime::Timed {
            start,
            end,
            time_zone,
        } => {
            let tz: Tz = time_zone
                .parse()
                .map_err(|_| AssembleError::TimeZone(time_zone.clone()))?;
            EventTime::Timed {
                start: localize(tz, start.naive_local() + shift)?,
                end: localize(tz, end.naive_local() + shift)?,
                time_zone,
            }
        }
    })
}

fn localize(tz: Tz, local: NaiveDateTime) -> Result<DateTime<FixedOffset>, AssembleError> {
    calendar::localize(tz, local).map_err(|_| AssembleError::NonexistentLocalTime(local))
}

/// 같은 `candidate_group`에 두 건 이상 있으면 각 이벤트에 `multiple_candidates` 플래그와 다른 후보의
/// 시작 시각을 대안으로 붙인다 (PRD 5.4).
fn flag_candidates(drafts: &mut [Result<EventDraft, AssembleError>]) {
    let starts: Vec<(u32, usize, String)> = drafts
        .iter()
        .enumerate()
        .filter_map(|(i, d)| {
            let d = d.as_ref().ok()?;
            Some((d.candidate_group?, i, start_label(&d.time)))
        })
        .collect();
    for (group, index, _) in &starts {
        let alternatives: Vec<String> = starts
            .iter()
            .filter(|(g, i, _)| g == group && i != index)
            .map(|(_, _, label)| label.clone())
            .collect();
        if alternatives.is_empty() {
            continue;
        }
        if let Ok(draft) = &mut drafts[*index] {
            draft.ambiguities.push(Ambiguity {
                field: "start".to_string(),
                reason: AmbiguityReason::MultipleCandidates,
                alternatives,
            });
        }
    }
}

fn start_label(time: &EventTime) -> String {
    match time {
        EventTime::AllDay { start, .. } => start.to_string(),
        EventTime::Timed { start, .. } => format_local(start.naive_local(), true),
    }
}

fn format_local(at: NaiveDateTime, with_time: bool) -> String {
    if with_time {
        at.format("%Y-%m-%dT%H:%M").to_string()
    } else {
        at.date().to_string()
    }
}
