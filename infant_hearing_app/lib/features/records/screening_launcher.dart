import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/clinical/next_step.dart';
import '../../core/constants/route_constants.dart';
import '../../data/models/v2/child.dart';
import '../asha/providers/asha_provider.dart';
import '../baby/providers/baby_provider.dart';

/// Starts a screening for a specific child. Always selects the child first,
/// so the result is saved to the right record (previously ASHA-started tests
/// had no child selected and could not be saved).
class ScreeningLauncher {
  static void questionnaire(BuildContext context, Child child) {
    context.read<BabyProvider>().selectChild(child.childId);
    context.push(RouteConstants.questionnaire, extra: {
      'ageMonths': child.ageMonths,
      'infantId': child.childId,
      'filledByAsha': context.read<AshaProvider>().isLoggedIn,
    });
  }

  static void boa(BuildContext context, Child child) {
    context.read<BabyProvider>().selectChild(child.childId);
    context.push(RouteConstants.boaIntro);
  }

  static void milestones(BuildContext context, Child child) {
    context.read<BabyProvider>().selectChild(child.childId);
    context.push(RouteConstants.milestones, extra: {'childId': child.childId});
  }

  static void detail(BuildContext context, Child child) {
    context.read<BabyProvider>().selectChild(child.childId);
    context.push(RouteConstants.childDetail, extra: {'childId': child.childId});
  }

  /// Opens whatever the [step] recommends.
  static void forNextStep(BuildContext context, Child child, NextStep step) {
    switch (step.kind) {
      case NextStepKind.startQuestionnaire:
      case NextStepKind.repeatQuestionnaire:
        questionnaire(context, child);
        break;
      case NextStepKind.doBoa:
      case NextStepKind.repeatBoa:
        boa(context, child);
        break;
      case NextStepKind.seeAudiologist:
        detail(context, child);
        break;
      case NextStepKind.keepWatching:
        milestones(context, child);
        break;
    }
  }
}
