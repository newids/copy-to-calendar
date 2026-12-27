import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ko.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('ko')];

  /// No description provided for @appTitle.
  ///
  /// In ko, this message translates to:
  /// **'AI Copy To Calendar'**
  String get appTitle;

  /// No description provided for @messageLabel.
  ///
  /// In ko, this message translates to:
  /// **'일정 문구'**
  String get messageLabel;

  /// No description provided for @messageHint.
  ///
  /// In ko, this message translates to:
  /// **'담주 목욜 저녁 7시 강남역 2번 출구'**
  String get messageHint;

  /// No description provided for @analyze.
  ///
  /// In ko, this message translates to:
  /// **'분석'**
  String get analyze;

  /// No description provided for @analyzing.
  ///
  /// In ko, this message translates to:
  /// **'분석 중'**
  String get analyzing;

  /// No description provided for @sendsTo.
  ///
  /// In ko, this message translates to:
  /// **'분석을 누르면 문구를 이 주소로 보냅니다: {url}'**
  String sendsTo(String url);

  /// No description provided for @referenceDate.
  ///
  /// In ko, this message translates to:
  /// **'기준일: {date}'**
  String referenceDate(String date);

  /// No description provided for @noEvents.
  ///
  /// In ko, this message translates to:
  /// **'일정을 찾지 못했어요. 문구를 고쳐서 다시 분석해 주세요.'**
  String get noEvents;

  /// No description provided for @buildError.
  ///
  /// In ko, this message translates to:
  /// **'일정을 만들지 못했습니다: {message}'**
  String buildError(String message);

  /// No description provided for @failureInvalidSettings.
  ///
  /// In ko, this message translates to:
  /// **'분석 서버 설정을 확인해 주세요.'**
  String get failureInvalidSettings;

  /// No description provided for @failureInvalidRequest.
  ///
  /// In ko, this message translates to:
  /// **'문구를 분석할 수 없습니다.'**
  String get failureInvalidRequest;

  /// No description provided for @failureTransport.
  ///
  /// In ko, this message translates to:
  /// **'분석 서버에 연결하지 못했습니다. 주소와 서버 상태를 확인해 주세요.'**
  String get failureTransport;

  /// No description provided for @failureTimeout.
  ///
  /// In ko, this message translates to:
  /// **'분석 서버가 제시간에 응답하지 않았습니다.'**
  String get failureTimeout;

  /// No description provided for @failureRateLimited.
  ///
  /// In ko, this message translates to:
  /// **'요청이 많아 잠시 후 다시 시도해 주세요.'**
  String get failureRateLimited;

  /// No description provided for @failureInvalidOutput.
  ///
  /// In ko, this message translates to:
  /// **'모델의 답을 일정으로 읽지 못했습니다. 다시 분석하거나 다른 모델을 써 보세요.'**
  String get failureInvalidOutput;

  /// No description provided for @failureUnknown.
  ///
  /// In ko, this message translates to:
  /// **'알 수 없는 오류가 났습니다.'**
  String get failureUnknown;

  /// No description provided for @titleLabel.
  ///
  /// In ko, this message translates to:
  /// **'제목'**
  String get titleLabel;

  /// No description provided for @titleRequired.
  ///
  /// In ko, this message translates to:
  /// **'제목을 입력하면 등록할 수 있습니다.'**
  String get titleRequired;

  /// No description provided for @allDay.
  ///
  /// In ko, this message translates to:
  /// **'종일'**
  String get allDay;

  /// No description provided for @needsCheck.
  ///
  /// In ko, this message translates to:
  /// **'날짜와 시간을 확인해 주세요'**
  String get needsCheck;

  /// No description provided for @recurrenceUnsupported.
  ///
  /// In ko, this message translates to:
  /// **'이 반복 규칙은 아직 지원하지 않습니다. 한 번만 등록됩니다.'**
  String get recurrenceUnsupported;

  /// No description provided for @recurrenceDaily.
  ///
  /// In ko, this message translates to:
  /// **'{interval, plural, =1{매일} other{{interval}일마다}}'**
  String recurrenceDaily(int interval);

  /// No description provided for @recurrenceWeekly.
  ///
  /// In ko, this message translates to:
  /// **'{interval, plural, =1{매주} other{{interval}주마다}}'**
  String recurrenceWeekly(int interval);

  /// No description provided for @recurrenceMonthly.
  ///
  /// In ko, this message translates to:
  /// **'{interval, plural, =1{매월} other{{interval}개월마다}}'**
  String recurrenceMonthly(int interval);

  /// No description provided for @recurrenceYearly.
  ///
  /// In ko, this message translates to:
  /// **'{interval, plural, =1{매년} other{{interval}년마다}}'**
  String recurrenceYearly(int interval);

  /// No description provided for @recurrenceCount.
  ///
  /// In ko, this message translates to:
  /// **'총 {count}회'**
  String recurrenceCount(int count);

  /// No description provided for @register.
  ///
  /// In ko, this message translates to:
  /// **'캘린더에 등록'**
  String get register;

  /// No description provided for @registering.
  ///
  /// In ko, this message translates to:
  /// **'등록 중'**
  String get registering;

  /// No description provided for @registered.
  ///
  /// In ko, this message translates to:
  /// **'기본 캘린더에 등록했습니다'**
  String get registered;

  /// No description provided for @openInGoogleCalendar.
  ///
  /// In ko, this message translates to:
  /// **'Google Calendar에서 열기'**
  String get openInGoogleCalendar;

  /// No description provided for @openedInGoogleCalendar.
  ///
  /// In ko, this message translates to:
  /// **'브라우저에서 Google Calendar를 열었습니다. 그 화면에서 저장을 눌러야 등록됩니다.'**
  String get openedInGoogleCalendar;

  /// No description provided for @alreadyRegistered.
  ///
  /// In ko, this message translates to:
  /// **'이 시간에 이미 등록한 일정이 있습니다.'**
  String get alreadyRegistered;

  /// No description provided for @updated.
  ///
  /// In ko, this message translates to:
  /// **'기존 일정을 업데이트했습니다'**
  String get updated;

  /// No description provided for @dismissed.
  ///
  /// In ko, this message translates to:
  /// **'등록하지 않았습니다'**
  String get dismissed;

  /// No description provided for @reopen.
  ///
  /// In ko, this message translates to:
  /// **'다시 보기'**
  String get reopen;

  /// No description provided for @conflictTitle.
  ///
  /// In ko, this message translates to:
  /// **'겹치는 일정이 있습니다'**
  String get conflictTitle;

  /// No description provided for @conflictMore.
  ///
  /// In ko, this message translates to:
  /// **'외 {count}건'**
  String conflictMore(int count);

  /// No description provided for @conflictFirstOnly.
  ///
  /// In ko, this message translates to:
  /// **'반복 일정은 첫 회차만 기존 일정과 비교합니다.'**
  String get conflictFirstOnly;

  /// No description provided for @untitledEvent.
  ///
  /// In ko, this message translates to:
  /// **'제목 없음'**
  String get untitledEvent;

  /// No description provided for @duplicateTitle.
  ///
  /// In ko, this message translates to:
  /// **'이미 있는 일정입니다'**
  String get duplicateTitle;

  /// No description provided for @duplicateUpdateHint.
  ///
  /// In ko, this message translates to:
  /// **'업데이트하면 이 카드의 내용으로 바뀝니다.'**
  String get duplicateUpdateHint;

  /// No description provided for @duplicateKeepsLength.
  ///
  /// In ko, this message translates to:
  /// **'문구에 종료 시점이 없어 기존 일정의 길이를 유지합니다. 업데이트 후: {range}'**
  String duplicateKeepsLength(String range);

  /// No description provided for @duplicateUpdateOccurrenceHint.
  ///
  /// In ko, this message translates to:
  /// **'반복 일정입니다. 업데이트하면 이 회차만 카드의 내용으로 바뀌고 반복 규칙은 그대로입니다.'**
  String get duplicateUpdateOccurrenceHint;

  /// No description provided for @duplicateReadOnly.
  ///
  /// In ko, this message translates to:
  /// **'읽기 전용 캘린더의 일정이라 업데이트할 수 없습니다.'**
  String get duplicateReadOnly;

  /// No description provided for @duplicateUpdate.
  ///
  /// In ko, this message translates to:
  /// **'업데이트'**
  String get duplicateUpdate;

  /// No description provided for @duplicateCreate.
  ///
  /// In ko, this message translates to:
  /// **'새로 등록'**
  String get duplicateCreate;

  /// No description provided for @calendarAccessDenied.
  ///
  /// In ko, this message translates to:
  /// **'캘린더 권한이 없습니다. 시스템 설정에서 캘린더 접근을 허용해 주세요.'**
  String get calendarAccessDenied;

  /// No description provided for @calendarNotFound.
  ///
  /// In ko, this message translates to:
  /// **'기본 캘린더가 없습니다. 캘린더 앱에서 기본 캘린더를 정해 주세요.'**
  String get calendarNotFound;

  /// No description provided for @calendarInvalidEvent.
  ///
  /// In ko, this message translates to:
  /// **'일정 내용이 올바르지 않아 등록하지 못했습니다.'**
  String get calendarInvalidEvent;

  /// No description provided for @calendarEventNotFound.
  ///
  /// In ko, this message translates to:
  /// **'기존 일정을 찾지 못했습니다. 그사이 바뀌었거나 삭제된 것 같습니다.'**
  String get calendarEventNotFound;

  /// No description provided for @calendarSaveFailed.
  ///
  /// In ko, this message translates to:
  /// **'캘린더에 저장하지 못했습니다.'**
  String get calendarSaveFailed;

  /// No description provided for @settings.
  ///
  /// In ko, this message translates to:
  /// **'분석 서버'**
  String get settings;

  /// No description provided for @serverKind.
  ///
  /// In ko, this message translates to:
  /// **'종류'**
  String get serverKind;

  /// No description provided for @serverOllama.
  ///
  /// In ko, this message translates to:
  /// **'Ollama'**
  String get serverOllama;

  /// No description provided for @serverOpenAiCompat.
  ///
  /// In ko, this message translates to:
  /// **'LM Studio 등 OpenAI 호환 서버'**
  String get serverOpenAiCompat;

  /// No description provided for @serverCloud.
  ///
  /// In ko, this message translates to:
  /// **'파싱 프록시'**
  String get serverCloud;

  /// No description provided for @serverUrl.
  ///
  /// In ko, this message translates to:
  /// **'주소'**
  String get serverUrl;

  /// No description provided for @serverModel.
  ///
  /// In ko, this message translates to:
  /// **'모델 이름'**
  String get serverModel;

  /// No description provided for @save.
  ///
  /// In ko, this message translates to:
  /// **'저장'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In ko, this message translates to:
  /// **'취소'**
  String get cancel;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ko'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ko':
      return AppLocalizationsKo();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
