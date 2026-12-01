import '../../../core/localization/app_localizations.dart';
import '../domain/boa_models.dart';
import 'state/boa_state.dart';

/// BOA test texts on screen, in the app's language.
///
/// The English labels on the enums themselves stay as they are: they are
/// used in the clinical PDF, which is kept in English for the hospital.
extension BoaTexts on AppLocalizations {
  String scene(BoaSceneStatus s) => tr(switch (s) {
        BoaSceneStatus.unknown => 'btSceneChecking',
        BoaSceneStatus.ok => 'btSceneOk',
        BoaSceneStatus.tooDark => 'btSceneDark',
        BoaSceneStatus.noContent => 'btSceneCovered',
        BoaSceneStatus.unstable => 'btSceneMoving',
      });

  String noise(BoaNoiseStatus s) => tr(switch (s) {
        BoaNoiseStatus.ideal => 'btNoiseIdeal',
        BoaNoiseStatus.acceptable => 'btNoiseOk',
        BoaNoiseStatus.noisy => 'btNoiseNoisy',
        BoaNoiseStatus.invalid => 'btNoiseTooLoud',
      });

  String frequency(BoaFrequency f) => tr(switch (f) {
        BoaFrequency.freq1kHz => 'btFreq1k',
        BoaFrequency.freq3kHz => 'btFreq3k',
        BoaFrequency.broadbandNoise => 'btFreqBroadband',
        BoaFrequency.warbleTone => 'btFreqWarble',
        BoaFrequency.voice => 'btFreqVoice',
      });

  String levelNote(BoaDbLevel l) => tr(switch (l) {
        BoaDbLevel.db70 => 'btLevel70',
        BoaDbLevel.db45 => 'btLevel45',
        BoaDbLevel.db90 => 'btLevel90',
      });

  /// What the observer recorded.
  String observerResponse(BoaResponse r) => switch (r) {
        BoaResponse.responseDetected => boaResponse,
        BoaResponse.noResponse => boaNoResponse,
        BoaResponse.uncertain => boaUncertain,
      };

  String aiVerdict(BoaAiVerdict v) => switch (v) {
        BoaAiVerdict.response => boaResponse,
        BoaAiVerdict.noResponse => boaNoResponse,
        BoaAiVerdict.inconclusive => tr('btAiInconclusive'),
      };

  String responseType(BoaResponseType t) => tr(switch (t) {
        BoaResponseType.none => 'btTypeNone',
        BoaResponseType.startle => 'btTypeStartle',
        BoaResponseType.bodyMovement => 'btTypeMovement',
        BoaResponseType.stilling => 'btTypeStilling',
        BoaResponseType.eyeOpening => 'btTypeEyes',
      });

  /// One plain sentence for what the movement analysis found (its detailed
  /// English reason stays in the clinical PDF).
  String aiWhy(BoaTrialAnalysis a) => tr(switch (a.verdict) {
        BoaAiVerdict.response => switch (a.responseType) {
            BoaResponseType.startle => 'btAiWhyStartle',
            BoaResponseType.stilling => 'btAiWhyStilling',
            BoaResponseType.eyeOpening => 'btAiWhyEyes',
            _ => 'btAiWhyMovement',
          },
        BoaAiVerdict.noResponse => 'btAiWhyNone',
        BoaAiVerdict.inconclusive => 'btAiWhyUnclear',
      });

  String outcomeExplanation(BoaOutcome o) => tr(switch (o) {
        BoaOutcome.favorableHearingResponse => 'brExplainPass',
        BoaOutcome.monitor => 'brExplainMonitor',
        BoaOutcome.suspectedHearingLoss => 'brExplainRefer',
      });

  String outcomeRecommendation(BoaOutcome o) => tr(switch (o) {
        BoaOutcome.favorableHearingResponse => 'brRecommendPass',
        BoaOutcome.monitor => 'brRecommendMonitor',
        BoaOutcome.suspectedHearingLoss => 'brRecommendRefer',
      });
}
