import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:infant_hearing_app/core/constants/route_constants.dart';
import 'package:infant_hearing_app/core/providers/app_provider.dart';
import 'package:infant_hearing_app/core/providers/language_provider.dart';
import 'package:infant_hearing_app/features/auth/providers/auth_provider.dart';
import 'package:infant_hearing_app/features/asha/providers/asha_provider.dart';
import 'package:infant_hearing_app/features/parent/providers/parent_provider.dart';
import 'package:infant_hearing_app/features/baby/providers/baby_provider.dart';
import 'package:infant_hearing_app/data/models/v2/child.dart';
import 'package:infant_hearing_app/data/models/v2/screening.dart';

// Screens
import 'package:infant_hearing_app/features/auth/screens/splash_screen.dart';
import 'package:infant_hearing_app/features/auth/screens/phone_login_screen.dart';
import 'package:infant_hearing_app/features/auth/screens/register_screen.dart';
import 'package:infant_hearing_app/features/auth/screens/role_selection_screen.dart';
import 'package:infant_hearing_app/features/home/screens/main_layout_screen.dart';
import 'package:infant_hearing_app/features/asha/screens/asha_alerts_screen.dart';
import 'package:infant_hearing_app/features/asha/screens/asha_login_screen.dart';
import 'package:infant_hearing_app/features/asha/screens/asha_monthly_report_screen.dart';
import 'package:infant_hearing_app/features/asha/screens/asha_screening_log_screen.dart';
import 'package:infant_hearing_app/features/asha/screens/asha_village_screen.dart';
import 'package:infant_hearing_app/features/asha/screens/batch_registration_screen.dart';
import 'package:infant_hearing_app/features/boa/presentation/pages/boa_intro_screen.dart';
import 'package:infant_hearing_app/features/boa/presentation/pages/boa_wizard_screen.dart';
import 'package:infant_hearing_app/features/boa/presentation/pages/boa_test_screen.dart';
import 'package:infant_hearing_app/features/boa/presentation/pages/boa_result_screen.dart';
import 'package:infant_hearing_app/features/chatbot/screens/chatbot_screen.dart';
import 'package:infant_hearing_app/features/home/screens/medical_insights_screen.dart';
import 'package:infant_hearing_app/features/home/screens/milestone_check_screen.dart';
import 'package:infant_hearing_app/features/questionnaire/screens/questionnaire_screen.dart';
import 'package:infant_hearing_app/features/records/screens/child_report_screen.dart';
import 'package:infant_hearing_app/features/records/screens/screening_detail_screen.dart';
import 'package:infant_hearing_app/features/baby/screens/child_detail_screen.dart';
import 'package:infant_hearing_app/features/baby/screens/baby_profile_screen.dart';
import 'package:infant_hearing_app/features/parent/screens/parent_profile_screen.dart';

class AppRouter {
  /// Screens reachable without signing in.
  static const _authRoutes = {
    RouteConstants.roleSelection,
    RouteConstants.phoneLogin,
    RouteConstants.register,
    RouteConstants.ashaLogin,
  };

  static GoRouter router(Listenable refreshListenable) => GoRouter(
        initialLocation: RouteConstants.root,
        debugLogDiagnostics: false,
        refreshListenable: refreshListenable,
        redirect: (context, state) {
          final app = context.read<AppProvider>();
          final lang = context.read<LanguageProvider>();
          final auth = context.read<AuthProvider>();
          final asha = context.read<AshaProvider>();
          final parent = context.read<ParentProvider>();
          final baby = context.read<BabyProvider>();
          final loc = state.matchedLocation;

          // 1. Splash while preferences and the session are loading — also
          //    right after a sign-in, until that user's session has started.
          final sessionPending = auth.isAuthenticated && app.sessionUid != auth.uid;
          if (!app.isInitialized || !lang.initialized || sessionPending) {
            return loc == RouteConstants.root ? null : RouteConstants.root;
          }

          // 2. Not signed in: only the sign-in screens are allowed. (The app
          //    starts in English; the language can be changed on the first screen.)
          if (!auth.isAuthenticated) {
            return _authRoutes.contains(loc) ? null : RouteConstants.roleSelection;
          }

          final atEntry = loc == RouteConstants.root || _authRoutes.contains(loc);

          // 3. ASHA workers never go through the parent onboarding.
          if (asha.isLoggedIn) {
            if (atEntry || loc == RouteConstants.parentProfile) return RouteConstants.mainLayout;
            return null;
          }

          // 4. Parents: guardian profile, then the first child.
          if (!parent.hasParentData) {
            return loc == RouteConstants.parentProfile ? null : RouteConstants.parentProfile;
          }
          if (baby.isLoaded && !baby.hasChildren) {
            return loc == RouteConstants.babyProfile ? null : RouteConstants.babyProfile;
          }
          if (atEntry) return RouteConstants.mainLayout;
          return null;
        },
        routes: [
          GoRoute(path: RouteConstants.root, builder: (_, __) => const SplashScreen()),
          GoRoute(path: RouteConstants.roleSelection, builder: (_, __) => const RoleSelectionScreen()),
          GoRoute(path: RouteConstants.phoneLogin, builder: (_, __) => const PhoneLoginScreen()),
          GoRoute(path: RouteConstants.ashaLogin, builder: (_, __) => const AshaLoginScreen()),
          GoRoute(path: RouteConstants.register, builder: (_, __) => const RegisterScreen()),
          GoRoute(path: RouteConstants.mainLayout, builder: (_, __) => const MainLayoutScreen()),
          GoRoute(path: RouteConstants.parentProfile, builder: (_, __) => const ParentProfileScreen()),
          GoRoute(
            path: RouteConstants.babyProfile,
            builder: (_, state) {
              final extra = state.extra as Map<String, dynamic>?;
              return BabyProfileScreen(editChildId: extra?['childId'] as String?);
            },
          ),
          GoRoute(
            path: RouteConstants.childDetail,
            builder: (_, state) => ChildDetailScreen(childId: _childIdFrom(state)),
          ),
          GoRoute(
            path: RouteConstants.ashaInfantDetail,
            builder: (_, state) => ChildDetailScreen(childId: _childIdFrom(state)),
          ),
          GoRoute(
            path: RouteConstants.ashaVillage,
            builder: (_, state) {
              final extra = state.extra as Map<String, dynamic>?;
              return AshaVillageScreen(village: extra?['village'] as String? ?? '');
            },
          ),
          GoRoute(path: RouteConstants.ashaBatchRegistration, builder: (_, __) => const BatchRegistrationScreen()),
          GoRoute(path: RouteConstants.ashaScreeningHistory, builder: (_, __) => const AshaScreeningLogScreen()),
          GoRoute(path: RouteConstants.ashaNotifications, builder: (_, __) => const AshaAlertsScreen()),
          GoRoute(path: RouteConstants.ashaAshaReport, builder: (_, __) => const AshaMonthlyReportScreen()),
          GoRoute(
            path: RouteConstants.ashaChildReport,
            builder: (_, state) => ChildReportScreen(childId: _childIdFrom(state)),
          ),
          GoRoute(path: RouteConstants.boaIntro, builder: (_, __) => const BoaIntroScreen()),
          GoRoute(path: RouteConstants.boaWizard, builder: (_, __) => const BoaWizardScreen()),
          GoRoute(path: RouteConstants.boaTest, builder: (_, __) => const BoaTestScreen()),
          GoRoute(path: RouteConstants.boaResult, builder: (_, __) => const BoaResultScreen()),
          GoRoute(path: RouteConstants.chatbot, builder: (_, __) => const ChatbotScreen()),
          GoRoute(path: RouteConstants.medicalInsights, builder: (_, __) => const MedicalInsightsScreen()),
          GoRoute(
            path: RouteConstants.milestones,
            builder: (_, state) => MilestoneCheckScreen(childId: _childIdFrom(state)),
          ),
          GoRoute(
            path: RouteConstants.screeningDetail,
            builder: (_, state) {
              final extra = state.extra as Map<String, dynamic>?;
              return ScreeningDetailScreen(
                screening: extra?['screening'] as Screening,
                child: extra?['child'] as Child?,
              );
            },
          ),
          GoRoute(
            path: RouteConstants.questionnaire,
            builder: (_, state) => QuestionnaireScreen(arguments: state.extra as Map<String, dynamic>?),
          ),
        ],
      );

  /// Accepts `extra: {'childId': id}` or the legacy `extra: {'infant': child}`.
  static String? _childIdFrom(GoRouterState state) {
    final extra = state.extra;
    if (extra is Map<String, dynamic>) {
      final id = extra['childId'];
      if (id is String) return id;
      final infant = extra['infant'];
      if (infant is Child) return infant.childId;
    }
    return null;
  }
}
