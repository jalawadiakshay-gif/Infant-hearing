/// Route paths used with GoRouter (see core/navigation/app_router.dart).
abstract class RouteConstants {
  // ── Bootstrap ──────────────────────────────────────────────────
  static const String root           = '/';

  // ── Auth ───────────────────────────────────────────────────────
  static const String register        = '/register';
  static const String phoneLogin      = '/phone-login';
  static const String roleSelection   = '/role-selection';

  // ── Profile ────────────────────────────────────────────────────
  static const String parentProfile        = '/parent-profile';
  static const String babyProfile          = '/baby-profile';
  static const String childDetail          = '/child-detail';

  // ── Core flow ──────────────────────────────────────────────────
  static const String mainLayout          = '/mainLayout';
  static const String questionnaire       = '/questionnaire';

  // ── Features ───────────────────────────────────────────────────
  static const String chatbot  = '/chatbot';
  static const String medicalInsights = '/medical-insights';
  static const String milestones = '/milestones';
  static const String screeningDetail = '/screening-detail';

  // ── BOA Module ─────────────────────────────────────────────────
  static const String boaTest      = '/boa-test';     // legacy alias kept
  static const String boaIntro     = '/boa-intro';
  static const String boaWizard    = '/boa-wizard';
  static const String boaResult    = '/boa-result';

  // ── ASHA Module ────────────────────────────────────────────────
  static const String ashaLogin           = '/asha-login';
  static const String ashaVillage         = '/asha-village';
  static const String ashaInfantDetail    = '/asha-infant-detail';
  static const String ashaBatchRegistration = '/asha-batch-registration';
  static const String ashaScreeningHistory  = '/asha-screening-history';
  static const String ashaNotifications     = '/asha-notifications';
  static const String ashaChildReport       = '/asha-child-report';
  static const String ashaAshaReport        = '/asha-report';
}
