import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:infant_hearing_app/core/constants/route_constants.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/providers/navigation_provider.dart';
import 'package:infant_hearing_app/core/services/notification_service.dart';
import 'package:infant_hearing_app/core/update/update_widgets.dart';
import 'package:infant_hearing_app/features/asha/providers/asha_provider.dart';
import 'package:infant_hearing_app/features/asha/screens/asha_dashboard_screen.dart';
import 'package:infant_hearing_app/features/care/providers/care_provider.dart';
import 'package:infant_hearing_app/features/care/screens/followups_screen.dart';
import 'package:infant_hearing_app/features/history/screens/history_screen.dart';
import 'package:infant_hearing_app/features/home/screens/home_screen.dart';
import 'package:infant_hearing_app/features/profile/screens/profile_screen.dart';
import 'package:infant_hearing_app/features/questionnaire/screens/screening_tab_screen.dart';
import 'package:infant_hearing_app/shared/widgets/clinical_widgets.dart';

/// Signed-in shell with role-specific tabs.
///
/// * Parent: Home · Screening · Records · Profile
/// * ASHA worker: Dashboard · Children · Follow-ups · Profile
class MainLayoutScreen extends StatefulWidget {
  const MainLayoutScreen({super.key});

  @override
  State<MainLayoutScreen> createState() => _MainLayoutScreenState();
}

class _MainLayoutScreenState extends State<MainLayoutScreen> {
  bool? _wasAsha;

  @override
  void initState() {
    super.initState();
    // A freshly created shell means a new sign-in: open on the first tab.
    context.read<NavigationProvider>().reset();
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerReminders());
  }

  /// Once: explain what the reminders are for before the phone asks for
  /// permission (Android 13+ / iOS).
  Future<void> _offerReminders() async {
    final notifications = NotificationService.instance;
    if (!mounted || !await notifications.shouldAskPermission() || !mounted) return;
    final l = AppLocalizations.of(context);
    final isAsha = context.read<AshaProvider>().isLoggedIn;
    final allow = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.notifications_active_outlined),
        title: Text(l.tr('notifAskTitle')),
        content: Text(l.tr(isAsha ? 'notifAskAsha' : 'notifAskParent')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l.tr('notifAskLater'))),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(l.tr('notifAskAllow'))),
        ],
      ),
    );
    if (allow == true) {
      await notifications.requestPermission();
    } else {
      await notifications.markPermissionAsked();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isAsha = context.select<AshaProvider, bool>((a) => a.isLoggedIn);
    final nav = context.watch<NavigationProvider>();
    final careAlerts = context.select<CareProvider, int>((c) => c.actionCount);

    // Role changed (sign-out / sign-in as someone else): start on tab 0.
    if (_wasAsha != null && _wasAsha != isAsha) {
      WidgetsBinding.instance.addPostFrameCallback((_) => nav.setIndex(0));
    }
    _wasAsha = isAsha;

    final screens = isAsha
        ? const [
            AshaDashboardScreen(),
            HistoryScreen(),
            FollowupsScreen(embedded: true),
            ProfileScreen(),
          ]
        : const [
            HomeScreen(),
            ScreeningTabScreen(),
            HistoryScreen(),
            ProfileScreen(),
          ];

    final destinations = isAsha
        ? [
            NavigationDestination(
              icon: const Icon(Icons.dashboard_outlined),
              selectedIcon: const Icon(Icons.dashboard_rounded),
              label: l.tr('navDashboard'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.child_care_outlined),
              selectedIcon: const Icon(Icons.child_care_rounded),
              label: l.tr('navChildren'),
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: careAlerts > 0,
                label: Text('$careAlerts'),
                child: const Icon(Icons.event_note_outlined),
              ),
              selectedIcon: const Icon(Icons.event_note_rounded),
              label: l.tr('navFollowups'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline_rounded),
              selectedIcon: const Icon(Icons.person_rounded),
              label: l.tr('navProfile'),
            ),
          ]
        : [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home_rounded),
              label: l.tr('navHome'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.hearing_outlined),
              selectedIcon: const Icon(Icons.hearing_rounded),
              label: l.tr('navScreening'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.folder_shared_outlined),
              selectedIcon: const Icon(Icons.folder_shared_rounded),
              label: l.tr('navRecords'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline_rounded),
              selectedIcon: const Icon(Icons.person_rounded),
              label: l.tr('navProfile'),
            ),
          ];

    final index = nav.currentIndex.clamp(0, screens.length - 1);
    // The Records / Children tab has its own "Register baby" button in the
    // same corner: the assistant button then sits just above it.
    final tabHasOwnButton = screens[index] is HistoryScreen;

    return Scaffold(
      body: IndexedStack(index: index, children: screens),
      // The baby health assistant (chatbot), always one tap away.
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: tabHasOwnButton ? 72 : 0),
        child: FloatingActionButton(
          heroTag: 'baby-health-assistant',
          tooltip: l.chatbot,
          onPressed: () => context.push(RouteConstants.chatbot),
          child: const Icon(Icons.chat_rounded),
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const UpdateBanner(),
          const OfflineBanner(),
          DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFD9E1EA))),
            ),
            child: NavigationBar(
              selectedIndex: index,
              onDestinationSelected: nav.setIndex,
              destinations: destinations,
            ),
          ),
        ],
      ),
    );
  }
}
