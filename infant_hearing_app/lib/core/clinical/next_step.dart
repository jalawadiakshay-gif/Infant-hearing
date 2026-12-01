import 'package:flutter/material.dart';

import '../../data/models/v2/child.dart';
import '../../data/models/v2/followup.dart';
import 'result_level.dart';

/// What should happen next for a child, in plain language.
enum NextStepKind {
  startQuestionnaire,
  doBoa,
  repeatQuestionnaire,
  repeatBoa,
  seeAudiologist,
  keepWatching,
}

class NextStep {
  final NextStepKind kind;
  final ResultLevel tone;
  final DateTime? due;

  const NextStep(this.kind, this.tone, {this.due});

  String get titleKey => switch (kind) {
        NextStepKind.startQuestionnaire => 'nextStartQTitle',
        NextStepKind.doBoa => 'nextBoaTitle',
        NextStepKind.repeatQuestionnaire => 'nextRepeatQTitle',
        NextStepKind.repeatBoa => 'nextRepeatBoaTitle',
        NextStepKind.seeAudiologist => 'nextAudiologyTitle',
        NextStepKind.keepWatching => 'nextWatchTitle',
      };

  String get bodyKey => switch (kind) {
        NextStepKind.startQuestionnaire => 'nextStartQBody',
        NextStepKind.doBoa => 'nextBoaBody',
        NextStepKind.repeatQuestionnaire => 'nextRepeatQBody',
        NextStepKind.repeatBoa => 'nextRepeatBoaBody',
        NextStepKind.seeAudiologist => 'nextAudiologyBody',
        NextStepKind.keepWatching => 'nextWatchBody',
      };

  String get actionKey => switch (kind) {
        NextStepKind.startQuestionnaire => 'actionStartQuestionnaire',
        NextStepKind.doBoa => 'actionStartBoa',
        NextStepKind.repeatQuestionnaire => 'actionRepeatQuestionnaire',
        NextStepKind.repeatBoa => 'actionRepeatBoa',
        NextStepKind.seeAudiologist => 'actionViewReferral',
        NextStepKind.keepWatching => 'actionCheckMilestones',
      };

  IconData get icon => switch (kind) {
        NextStepKind.startQuestionnaire => Icons.assignment_rounded,
        NextStepKind.doBoa => Icons.graphic_eq_rounded,
        NextStepKind.repeatQuestionnaire => Icons.replay_rounded,
        NextStepKind.repeatBoa => Icons.replay_rounded,
        NextStepKind.seeAudiologist => Icons.local_hospital_rounded,
        NextStepKind.keepWatching => Icons.child_care_rounded,
      };

  static NextStep forChild(Child c, {Followup? openFollowup}) {
    if (c.lastScreeningDate == null) {
      return const NextStep(NextStepKind.startQuestionnaire, ResultLevel.pending);
    }
    final level = ResultLevel.of(c.lastScreeningResult ?? c.status);
    final isBoa = c.lastScreeningType == 'boa';
    switch (level) {
      case ResultLevel.refer:
        return isBoa
            ? NextStep(NextStepKind.seeAudiologist, ResultLevel.refer, due: openFollowup?.visitDate)
            : NextStep(NextStepKind.doBoa, ResultLevel.refer, due: openFollowup?.visitDate);
      case ResultLevel.monitor:
        return NextStep(
          isBoa ? NextStepKind.repeatBoa : NextStepKind.repeatQuestionnaire,
          ResultLevel.monitor,
          due: openFollowup?.visitDate,
        );
      case ResultLevel.pass:
        return const NextStep(NextStepKind.keepWatching, ResultLevel.pass);
      case ResultLevel.pending:
        return const NextStep(NextStepKind.startQuestionnaire, ResultLevel.pending);
    }
  }
}
