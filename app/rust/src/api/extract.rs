//! 붙여 넣은 문구를 LLM으로 추출해 검토 카드로 만든다 (PRD 5.1·5.6, ADR 0004·0006).
//! 캘린더에는 쓰지 않는다.

use std::time::Duration;

use c2c_core::context::{ParseContext, TimeDefaults, WeekRules, WorkingHours};
use c2c_core::providers::{
    CloudProvider, LlmError, LlmProvider, OllamaProvider, OpenAiCompatProvider, extract_with_retry,
};
use chrono::NaiveDateTime;

use super::drafts::{DraftBuild, build_drafts};

/// PRD 5.6의 로컬 서버 기본 타임아웃.
const TIMEOUT: Duration = Duration::from_secs(30);

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LlmKind {
    Ollama,
    OpenAiCompat,
    /// 파싱 프록시 (`proxy/`).
    Cloud,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LlmConfig {
    pub kind: LlmKind,
    pub base_url: String,
    /// 프록시는 모델을 서버에서 정하므로 쓰지 않는다.
    pub model: String,
    /// 프록시 레이트 리밋용 익명 ID. 로컬 서버에는 보내지 않는다.
    pub device_id: String,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ExtractFailureKind {
    InvalidSettings,
    InvalidRequest,
    Transport,
    Timeout,
    RateLimited,
    InvalidOutput,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ExtractFailure {
    pub kind: ExtractFailureKind,
    pub detail: String,
}

impl ExtractFailure {
    fn new(kind: ExtractFailureKind, detail: impl ToString) -> Self {
        Self {
            kind,
            detail: detail.to_string(),
        }
    }
}

impl From<LlmError> for ExtractFailure {
    fn from(error: LlmError) -> Self {
        let kind = match error {
            LlmError::Transport(_) => ExtractFailureKind::Transport,
            LlmError::Timeout => ExtractFailureKind::Timeout,
            LlmError::RateLimited => ExtractFailureKind::RateLimited,
            LlmError::InvalidOutput(_) => ExtractFailureKind::InvalidOutput,
        };
        Self::new(kind, error)
    }
}

/// `reference`는 "오늘"의 기준이 되는 로컬 일시 `YYYY-MM-DDTHH:MM:SS`, `time_zone`은 IANA 이름.
/// 일정이 없으면 카드와 오류가 모두 빈 결과를 돌려준다.
pub fn extract_drafts(
    text: String,
    reference: String,
    time_zone: String,
    config: LlmConfig,
) -> Result<DraftBuild, ExtractFailure> {
    if text.trim().is_empty() {
        return Err(ExtractFailure::new(
            ExtractFailureKind::InvalidRequest,
            "문구가 비어 있음",
        ));
    }
    let reference: NaiveDateTime = reference.parse().map_err(|e| {
        ExtractFailure::new(
            ExtractFailureKind::InvalidRequest,
            format!("기준 일시 형식 오류: {e}"),
        )
    })?;
    let context = ParseContext {
        reference,
        time_zone,
        working_hours: WorkingHours::default(),
        defaults: TimeDefaults::default(),
        week: WeekRules::default(),
        recent_locations: Vec::new(),
    };
    let provider = provider(&config)?;
    let extraction = extract_with_retry(provider.as_ref(), &text, &context)?;
    Ok(build_drafts(&extraction, &context))
}

/// 기기의 IANA 시간대 이름.
#[flutter_rust_bridge::frb(sync)]
pub fn local_time_zone() -> Result<String, String> {
    iana_time_zone::get_timezone().map_err(|e| e.to_string())
}

fn provider(config: &LlmConfig) -> Result<Box<dyn LlmProvider>, ExtractFailure> {
    let invalid = |detail: &str| ExtractFailure::new(ExtractFailureKind::InvalidSettings, detail);
    let url = config.base_url.trim();
    let model = config.model.trim();
    if !url.starts_with("http://") && !url.starts_with("https://") {
        return Err(invalid("주소는 http:// 또는 https://로 시작해야 함"));
    }
    if config.kind != LlmKind::Cloud && model.is_empty() {
        return Err(invalid("모델 이름이 비어 있음"));
    }
    Ok(match config.kind {
        LlmKind::Ollama => Box::new(OllamaProvider::new(url, model, TIMEOUT)),
        LlmKind::OpenAiCompat => Box::new(OpenAiCompatProvider::new(url, model, None, TIMEOUT)),
        LlmKind::Cloud => {
            // 원문이 인터넷으로 나가므로 평문 전송은 개발용 로컬 프록시에만 허용한다
            if url.starts_with("http://") && !is_loopback(url) {
                return Err(invalid("프록시 주소는 https://여야 함"));
            }
            Box::new(CloudProvider::new(url, &config.device_id, TIMEOUT))
        }
    })
}

fn is_loopback(url: &str) -> bool {
    let authority = url
        .trim_start_matches("http://")
        .split(['/', '?', '#'])
        .next()
        .unwrap_or_default();
    let host = authority
        .rsplit_once(':')
        .map_or(authority, |(host, _)| host);
    // `http://localhost:x@example.com`처럼 사용자 정보로 위장한 주소를 막는다
    !authority.contains('@') && matches!(host, "localhost" | "127.0.0.1" | "[::1]")
}
