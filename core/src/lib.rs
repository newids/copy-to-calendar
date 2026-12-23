//! `c2c-core` — AI Copy To Calendar(C2C) 공통 코어.
//!
//! LLM은 의미 해석만 하고, 날짜 확정·시간대·검증은 이 크레이트의 결정적 코드가 맡는다 (PRD 5절).
//! LLM 어댑터는 [`providers`]에 있다 (ADR 0004).

pub mod assemble;
pub mod calendar;
pub mod context;
pub mod holidays;
pub mod providers;
pub mod recurrence;
pub mod relative;
pub mod schedule;
pub mod schema;
