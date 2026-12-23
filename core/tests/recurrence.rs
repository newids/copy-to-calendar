use c2c_core::recurrence::{Frequency, Recurrence, RecurrenceError};

/// 입력, 주기, 간격, 요일, 횟수
type Case = (&'static str, Frequency, u32, &'static [u8], Option<u32>);

fn weekdays(rule: &Recurrence) -> Vec<u8> {
    rule.weekdays.iter().map(|d| d.number()).collect()
}

#[test]
fn supported_rules_are_parsed() {
    let cases: [Case; 6] = [
        ("FREQ=WEEKLY;BYDAY=MO", Frequency::Weekly, 1, &[1], None),
        (
            "RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=TU,TH",
            Frequency::Weekly,
            2,
            &[2, 4],
            None,
        ),
        ("freq=daily;count=5", Frequency::Daily, 1, &[], Some(5)),
        ("FREQ=MONTHLY", Frequency::Monthly, 1, &[], None),
        ("FREQ=YEARLY;", Frequency::Yearly, 1, &[], None),
        ("FREQ=WEEKLY;BYDAY=SU", Frequency::Weekly, 1, &[7], None),
    ];
    for (input, frequency, interval, days, count) in cases {
        let rule: Recurrence = input.parse().unwrap_or_else(|e| panic!("{input}: {e}"));
        assert_eq!(rule.frequency, frequency, "{input}");
        assert_eq!(rule.interval, interval, "{input}");
        assert_eq!(weekdays(&rule), days, "{input}");
        assert_eq!(rule.count, count, "{input}");
    }
}

/// 일부만 반영하면 다른 일정이 등록되므로, 모르는 항목이 있으면 규칙 전체를 거부한다.
#[test]
fn unsupported_or_malformed_rules_are_rejected() {
    for input in [
        "",
        "매주 월요일",
        "BYDAY=MO",
        "FREQ=HOURLY",
        "FREQ=WEEKLY;BYDAY=XX",
        "FREQ=WEEKLY;INTERVAL=0",
        "FREQ=WEEKLY;COUNT=0",
        "FREQ=WEEKLY;COUNT=many",
        "FREQ=WEEKLY;FREQ=DAILY",
        // 요일은 매주 반복에서만 쓴다
        "FREQ=MONTHLY;BYDAY=1MO",
        "FREQ=MONTHLY;BYDAY=MO",
        "FREQ=MONTHLY;BYMONTHDAY=15",
        // 모델이 계산한 종료 날짜는 믿지 않는다 (CLAUDE.md 규칙 2)
        "FREQ=WEEKLY;UNTIL=20261231",
    ] {
        let result: Result<Recurrence, RecurrenceError> = input.parse();
        assert!(result.is_err(), "{input}");
    }
}
