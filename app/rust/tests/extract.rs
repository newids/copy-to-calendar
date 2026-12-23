//! 목 LLM 서버로 문구 → 추출 → 카드 경로를 확인한다.

use std::io::{BufRead, BufReader, Read, Write};
use std::net::TcpListener;
use std::sync::mpsc::{Receiver, channel};
use std::thread;

use c2c_bridge::api::drafts::{CardFrequency, CardRecurrence, DraftBuild};
use c2c_bridge::api::extract::{
    ExtractFailure, ExtractFailureKind, LlmConfig, LlmKind, extract_drafts,
};

const REFERENCE: &str = "2026-10-19T09:00:00";

/// 응답을 순서대로 하나씩 돌려주고, 받은 요청 본문을 채널로 넘긴다.
fn serve(responses: Vec<(u16, String)>) -> (String, Receiver<String>) {
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let url = format!("http://{}", listener.local_addr().unwrap());
    let (sender, receiver) = channel();
    thread::spawn(move || {
        for (status, body) in responses {
            let (mut stream, _) = listener.accept().unwrap();
            let mut reader = BufReader::new(stream.try_clone().unwrap());
            let mut length = 0;
            loop {
                let mut line = String::new();
                reader.read_line(&mut line).unwrap();
                if let Some(value) = line.to_ascii_lowercase().strip_prefix("content-length:") {
                    length = value.trim().parse().unwrap();
                }
                if line.trim().is_empty() {
                    break;
                }
            }
            let mut request = vec![0; length];
            reader.read_exact(&mut request).unwrap();
            sender.send(String::from_utf8(request).unwrap()).unwrap();
            write!(
                stream,
                "HTTP/1.1 {status} X\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{body}",
                body.len()
            )
            .unwrap();
        }
    });
    (url, receiver)
}

fn ollama_reply(extraction: &str) -> (u16, String) {
    let body = serde_json::json!({"message": {"content": extraction}});
    (200, body.to_string())
}

fn config(kind: LlmKind, base_url: &str) -> LlmConfig {
    LlmConfig {
        kind,
        base_url: base_url.into(),
        model: "test-model".into(),
        device_id: "device".into(),
    }
}

fn extract(url: &str) -> Result<DraftBuild, ExtractFailure> {
    extract_drafts(
        "문구".into(),
        REFERENCE.into(),
        "Asia/Seoul".into(),
        config(LlmKind::Ollama, url),
    )
}

fn extract_reply(extraction: &str) -> DraftBuild {
    let (url, _requests) = serve(vec![ollama_reply(extraction)]);
    extract(&url).unwrap()
}

fn failure_kind(config: LlmConfig) -> ExtractFailureKind {
    extract_drafts("문구".into(), REFERENCE.into(), "Asia/Seoul".into(), config)
        .unwrap_err()
        .kind
}

#[test]
fn text_becomes_a_card_with_the_date_resolved_by_core() {
    let (url, requests) = serve(vec![ollama_reply(
        r#"{"events":[{"title":null,"start":{"relative":{"week_offset":1,"weekday":4,"time_word":"저녁","hour":7},"confidence":0.9},"location":"강남역 2번 출구"}]}"#,
    )]);
    let cards = extract(&url).unwrap().cards;
    assert_eq!(cards.len(), 1);
    assert_eq!(cards[0].start, "2026-10-29T19:00");
    assert_eq!(cards[0].end, "2026-10-29T20:00");
    assert_eq!(cards[0].time_zone, "Asia/Seoul");
    assert_eq!(cards[0].location.as_deref(), Some("강남역 2번 출구"));
    assert!(!cards[0].all_day);
    assert!(requests.recv().unwrap().contains("문구"));
}

#[test]
fn event_without_time_is_all_day() {
    let cards = extract_reply(
        r#"{"events":[{"title":"워크숍","start":{"relative":{"day_offset":1},"confidence":0.9}}]}"#,
    )
    .cards;
    assert!(cards[0].all_day);
    assert_eq!(cards[0].start, "2026-10-20");
}

#[test]
fn weekly_rule_is_kept_and_unsupported_rule_is_reported() {
    let cards = extract_reply(
        r#"{"events":[
        {"title":"스탠드업","start":{"relative":{"weekday":1,"hour":9},"confidence":0.9},"recurrence":"FREQ=WEEKLY;BYDAY=MO"},
        {"title":"월례회","start":{"relative":{"day_offset":1},"confidence":0.9},"recurrence":"FREQ=MONTHLY;BYDAY=1MO"}]}"#,
    )
    .cards;
    let weekly = CardRecurrence {
        frequency: CardFrequency::Weekly,
        interval: 1,
        weekdays: vec![1],
        count: None,
    };
    assert_eq!(cards[0].recurrence, Some(weekly));
    assert!(!cards[0].is_recurrence_unsupported);
    assert_eq!(cards[1].recurrence, None);
    assert!(cards[1].is_recurrence_unsupported);
}

/// "매주 수 9시"에서 모델이 요일을 반복 규칙에만 넣은 경우.
#[test]
fn weekly_start_moves_to_the_first_repeated_weekday() {
    let cards = extract_reply(
        r#"{"events":[
        {"title":"회의","start":{"relative":{"day_offset":0,"hour":9},"confidence":0.9},"recurrence":"FREQ=WEEKLY;BYDAY=WE"},
        {"title":"당번","start":{"relative":{"day_offset":1},"confidence":0.9},"recurrence":"FREQ=WEEKLY;BYDAY=MO"},
        {"title":"운동","start":{"relative":{"day_offset":0,"hour":9},"confidence":0.9},"recurrence":"FREQ=WEEKLY;BYDAY=MO,WE"}]}"#,
    )
    .cards;
    assert_eq!(cards[0].start, "2026-10-21T09:00");
    assert_eq!(cards[0].end, "2026-10-21T10:00");
    assert_eq!(cards[1].start, "2026-10-26");
    assert_eq!(cards[2].start, "2026-10-19T09:00");
}

#[test]
fn one_failed_event_keeps_the_other_cards() {
    let build = extract_reply(
        r#"{"events":[
        {"title":"실패","start":{"relative":{"holiday":{"name":"없는 공휴일"}},"confidence":0.9}},
        {"title":"성공","start":{"relative":{"day_offset":1},"confidence":0.9}}]}"#,
    );
    assert_eq!(build.cards.len(), 1);
    assert_eq!(build.cards[0].title.as_deref(), Some("성공"));
    assert_eq!(build.errors.len(), 1);
}

#[test]
fn message_without_events_is_an_empty_build() {
    let build = extract_reply(r#"{"events":[],"no_event_found":true}"#);
    assert!(build.cards.is_empty() && build.errors.is_empty());
}

#[test]
fn malformed_output_is_retried_once_then_reported() {
    let (url, _requests) = serve(vec![
        ollama_reply("일정은 다음과 같습니다"),
        ollama_reply(r#"{"events":[]}"#),
    ]);
    assert!(extract(&url).is_ok());

    let (url, _requests) = serve(vec![ollama_reply("{"), ollama_reply("{")]);
    assert_eq!(
        extract(&url).unwrap_err().kind,
        ExtractFailureKind::InvalidOutput
    );
}

#[test]
fn server_errors_are_mapped() {
    let (url, _requests) = serve(vec![(429, "{}".into()), (500, "{}".into())]);
    assert_eq!(
        extract(&url).unwrap_err().kind,
        ExtractFailureKind::RateLimited
    );
    assert_eq!(
        extract(&url).unwrap_err().kind,
        ExtractFailureKind::Transport
    );
}

#[test]
fn invalid_settings_never_reach_the_network() {
    let blank_model = LlmConfig {
        model: " ".into(),
        ..config(LlmKind::Ollama, "http://localhost:1")
    };
    for config in [
        config(LlmKind::Ollama, ""),
        config(LlmKind::OpenAiCompat, "localhost:1234/v1"),
        blank_model,
        // 원문을 평문으로 인터넷에 보내지 않는다
        config(LlmKind::Cloud, "http://proxy.example.com"),
        config(LlmKind::Cloud, "http://localhost.example.com:8787"),
        config(LlmKind::Cloud, "http://localhost:x@example.com"),
    ] {
        assert_eq!(failure_kind(config), ExtractFailureKind::InvalidSettings);
    }
    // 개발용 로컬 프록시는 허용한다 (연결 실패까지 간다)
    assert_eq!(
        failure_kind(config(LlmKind::Cloud, "http://127.0.0.1:1")),
        ExtractFailureKind::Transport
    );
}

#[test]
fn blank_text_and_bad_reference_are_rejected() {
    for (text, reference) in [(" \n", REFERENCE), ("문구", "어제")] {
        let failure = extract_drafts(
            text.into(),
            reference.into(),
            "Asia/Seoul".into(),
            config(LlmKind::Ollama, "http://127.0.0.1:1"),
        )
        .unwrap_err();
        assert_eq!(failure.kind, ExtractFailureKind::InvalidRequest);
    }
}
