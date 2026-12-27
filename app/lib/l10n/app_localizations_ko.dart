// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appTitle => 'AI Copy To Calendar';

  @override
  String get messageLabel => '일정 문구';

  @override
  String get messageHint => '담주 목욜 저녁 7시 강남역 2번 출구';

  @override
  String get analyze => '분석';

  @override
  String get analyzing => '분석 중';

  @override
  String sendsTo(String url) {
    return '분석을 누르면 문구를 이 주소로 보냅니다: $url';
  }

  @override
  String referenceDate(String date) {
    return '기준일: $date';
  }

  @override
  String get noEvents => '일정을 찾지 못했어요. 문구를 고쳐서 다시 분석해 주세요.';

  @override
  String buildError(String message) {
    return '일정을 만들지 못했습니다: $message';
  }

  @override
  String get failureInvalidSettings => '분석 서버 설정을 확인해 주세요.';

  @override
  String get failureInvalidRequest => '문구를 분석할 수 없습니다.';

  @override
  String get failureTransport => '분석 서버에 연결하지 못했습니다. 주소와 서버 상태를 확인해 주세요.';

  @override
  String get failureTimeout => '분석 서버가 제시간에 응답하지 않았습니다.';

  @override
  String get failureRateLimited => '요청이 많아 잠시 후 다시 시도해 주세요.';

  @override
  String get failureInvalidOutput =>
      '모델의 답을 일정으로 읽지 못했습니다. 다시 분석하거나 다른 모델을 써 보세요.';

  @override
  String get failureUnknown => '알 수 없는 오류가 났습니다.';

  @override
  String get titleLabel => '제목';

  @override
  String get titleRequired => '제목을 입력하면 등록할 수 있습니다.';

  @override
  String get allDay => '종일';

  @override
  String get needsCheck => '날짜와 시간을 확인해 주세요';

  @override
  String get recurrenceUnsupported => '이 반복 규칙은 아직 지원하지 않습니다. 한 번만 등록됩니다.';

  @override
  String recurrenceDaily(int interval) {
    String _temp0 = intl.Intl.pluralLogic(
      interval,
      locale: localeName,
      other: '$interval일마다',
      one: '매일',
    );
    return '$_temp0';
  }

  @override
  String recurrenceWeekly(int interval) {
    String _temp0 = intl.Intl.pluralLogic(
      interval,
      locale: localeName,
      other: '$interval주마다',
      one: '매주',
    );
    return '$_temp0';
  }

  @override
  String recurrenceMonthly(int interval) {
    String _temp0 = intl.Intl.pluralLogic(
      interval,
      locale: localeName,
      other: '$interval개월마다',
      one: '매월',
    );
    return '$_temp0';
  }

  @override
  String recurrenceYearly(int interval) {
    String _temp0 = intl.Intl.pluralLogic(
      interval,
      locale: localeName,
      other: '$interval년마다',
      one: '매년',
    );
    return '$_temp0';
  }

  @override
  String recurrenceCount(int count) {
    return '총 $count회';
  }

  @override
  String get register => '캘린더에 등록';

  @override
  String get registering => '등록 중';

  @override
  String get registered => '기본 캘린더에 등록했습니다';

  @override
  String get openInGoogleCalendar => 'Google Calendar에서 열기';

  @override
  String get openedInGoogleCalendar =>
      '브라우저에서 Google Calendar를 열었습니다. 그 화면에서 저장을 눌러야 등록됩니다.';

  @override
  String get alreadyRegistered => '이 시간에 이미 등록한 일정이 있습니다.';

  @override
  String get updated => '기존 일정을 업데이트했습니다';

  @override
  String get dismissed => '등록하지 않았습니다';

  @override
  String get reopen => '다시 보기';

  @override
  String get conflictTitle => '겹치는 일정이 있습니다';

  @override
  String conflictMore(int count) {
    return '외 $count건';
  }

  @override
  String get conflictFirstOnly => '반복 일정은 첫 회차만 기존 일정과 비교합니다.';

  @override
  String get untitledEvent => '제목 없음';

  @override
  String get duplicateTitle => '이미 있는 일정입니다';

  @override
  String get duplicateUpdateHint => '업데이트하면 이 카드의 내용으로 바뀝니다.';

  @override
  String duplicateKeepsLength(String range) {
    return '문구에 종료 시점이 없어 기존 일정의 길이를 유지합니다. 업데이트 후: $range';
  }

  @override
  String get duplicateUpdateOccurrenceHint =>
      '반복 일정입니다. 업데이트하면 이 회차만 카드의 내용으로 바뀌고 반복 규칙은 그대로입니다.';

  @override
  String get duplicateReadOnly => '읽기 전용 캘린더의 일정이라 업데이트할 수 없습니다.';

  @override
  String get duplicateUpdate => '업데이트';

  @override
  String get duplicateCreate => '새로 등록';

  @override
  String get calendarAccessDenied => '캘린더 권한이 없습니다. 시스템 설정에서 캘린더 접근을 허용해 주세요.';

  @override
  String get calendarNotFound => '기본 캘린더가 없습니다. 캘린더 앱에서 기본 캘린더를 정해 주세요.';

  @override
  String get calendarInvalidEvent => '일정 내용이 올바르지 않아 등록하지 못했습니다.';

  @override
  String get calendarEventNotFound => '기존 일정을 찾지 못했습니다. 그사이 바뀌었거나 삭제된 것 같습니다.';

  @override
  String get calendarSaveFailed => '캘린더에 저장하지 못했습니다.';

  @override
  String get settings => '분석 서버';

  @override
  String get serverKind => '종류';

  @override
  String get serverOllama => 'Ollama';

  @override
  String get serverOpenAiCompat => 'LM Studio 등 OpenAI 호환 서버';

  @override
  String get serverCloud => '파싱 프록시';

  @override
  String get serverUrl => '주소';

  @override
  String get serverModel => '모델 이름';

  @override
  String get save => '저장';

  @override
  String get cancel => '취소';
}
