import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:infant_hearing_app/core/constants/route_constants.dart';
import 'package:infant_hearing_app/core/localization/app_localizations.dart';
import 'package:infant_hearing_app/core/theme/app_colors.dart';
import 'package:infant_hearing_app/core/theme/app_text_styles.dart';

import '../../../baby/providers/baby_provider.dart';
import '../../domain/boa_models.dart';
import '../../domain/boa_protocol.dart';
import '../../services/boa_native_bridge.dart';
import '../boa_texts.dart';
import '../controllers/boa_controller.dart';
import '../state/boa_state.dart';
import '../widgets/boa_response_buttons.dart';

const _ink = Color(0xFF0F172A); // slate 900 — camera workspace background

class BoaTestScreen extends StatefulWidget {
  const BoaTestScreen({super.key});

  @override
  State<BoaTestScreen> createState() => _BoaTestScreenState();
}

class _BoaTestScreenState extends State<BoaTestScreen> with WidgetsBindingObserver {
  late final BoaController _controller;
  bool _navigating = false;

  @override
  void initState() {
    super.initState();
    _controller = context.read<BoaController>();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    BoaNativeBridge.keepScreenOn(true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final baby = context.read<BabyProvider>().baby;
      if (baby != null) _controller.setInfantAge(baby.ageMonths);
      final key = (baby?.childId.isNotEmpty ?? false) ? baby!.childId : 'unassigned';
      _controller.initialize(childKey: key);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    BoaNativeBridge.keepScreenOn(false);
    _controller.releaseResources();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
        _controller.onAppPaused();
        break;
      case AppLifecycleState.resumed:
        _controller.onAppResumed();
        break;
      default:
        break;
    }
  }

  Future<void> _confirmExit() async {
    final s = _controller.state;
    if (s.trials.isEmpty && !s.isSessionRecording) {
      if (mounted) _leave();
      return;
    }
    final l = AppLocalizations.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.tr('btEndQ')),
        content: Text(l.tr('btEndBody')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.tr('btContinue'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text(l.tr('btEnd')),
          ),
        ],
      ),
    );
    if (leave == true && mounted) {
      await _controller.reset();
      if (mounted) _leave();
    }
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RouteConstants.mainLayout);
    }
  }

  Future<void> _confirmRestart() async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.tr('btRestartQ')),
        content: Text(l.tr('btRestartBody')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.cancel)),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l.tr('btRestart'))),
        ],
      ),
    );
    if (ok == true) await _controller.reset();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<BoaController>();
    final state = controller.state;
    final baby = context.read<BabyProvider>().baby;

    if (state.isComplete && !_navigating) {
      _navigating = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(RouteConstants.boaResult);
      });
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        backgroundColor: _ink,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _Header(
                state: state,
                infantName: baby?.name,
                infantAgeMonths: baby?.ageMonths,
                onClose: _confirmExit,
                onRestart: _confirmRestart,
                onFlip: controller.toggleCamera,
              ),
              Expanded(
                flex: 4,
                child: _CameraPane(controller: controller, state: state),
              ),
              Flexible(
                flex: 7,
                child: _ControlSheet(controller: controller, state: state),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Header ───────────────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  final BoaState state;
  final String? infantName;
  final int? infantAgeMonths;
  final VoidCallback onClose;
  final VoidCallback onRestart;
  final VoidCallback onFlip;

  const _Header({
    required this.state,
    required this.infantName,
    required this.infantAgeMonths,
    required this.onClose,
    required this.onRestart,
    required this.onFlip,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final canFlip = !state.isSessionRecording && !state.isTrialInProgress;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Row(
        children: [
          IconButton(
            tooltip: l.tr('close'),
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            onPressed: onClose,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.tr('boaTest'),
                    style: AppTextStyles.subheading1.copyWith(color: Colors.white)),
                Text(
                  [
                    if (infantName != null && infantName!.isNotEmpty) infantName!,
                    if (infantAgeMonths != null) l.tr('ageMonthsN', {'n': infantAgeMonths}),
                    if (state.trialNumber > 0) l.tr('btTrialN', {'n': state.trialNumber}),
                  ].join(' · ').ifEmpty(l.tr('btNoInfant')),
                  style: AppTextStyles.caption.copyWith(color: Colors.white70),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (state.isSessionRecording) _RecPill(ms: state.recordingMs),
          IconButton(
            tooltip: l.tr(canFlip ? 'btSwitchCamera' : 'btCameraLocked'),
            icon: Icon(Icons.cameraswitch_rounded,
                color: canFlip ? Colors.white : Colors.white24),
            onPressed: canFlip ? onFlip : null,
          ),
          IconButton(
            tooltip: l.tr('btRestartTip'),
            icon: const Icon(Icons.restart_alt_rounded, color: Colors.white),
            onPressed: state.isTrialInProgress ? null : onRestart,
          ),
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

class _RecPill extends StatelessWidget {
  final int ms;
  const _RecPill({required this.ms});

  @override
  Widget build(BuildContext context) {
    final s = ms ~/ 1000;
    final mm = (s ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return Semantics(
      label: AppLocalizations.of(context).tr('btRecSemantics', {'m': mm, 's': ss}),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.6)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.fiber_manual_record, size: 10, color: Color(0xFFF87171)),
          const SizedBox(width: 4),
          Text('REC $mm:$ss',
              style: const TextStyle(
                  color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()])),
        ]),
      ),
    );
  }
}

// ── Camera pane ──────────────────────────────────────────────────────────────

class _CameraPane extends StatelessWidget {
  final BoaController controller;
  final BoaState state;
  const _CameraPane({required this.controller, required this.state});

  Color get _guideColor {
    if (state.isPlaying) return const Color(0xFF60A5FA);
    if (!state.infantFramed) return Colors.white70;
    switch (state.sceneStatus) {
      case BoaSceneStatus.ok:        return const Color(0xFF34D399);
      case BoaSceneStatus.unstable:  return const Color(0xFFFBBF24);
      case BoaSceneStatus.tooDark:
      case BoaSceneStatus.noContent: return const Color(0xFFF87171);
      case BoaSceneStatus.unknown:   return Colors.white70;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cam = controller.cameraController;
    final ready = state.errorMessage == null && cam != null && cam.value.isInitialized;
    final last = state.trials.isEmpty ? null : state.trials.last;
    final showResult = last != null && state.phase == BoaTestPhase.idle && state.settleSecondsLeft > 0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: ColoredBox(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (state.errorMessage != null)
                _CameraError(message: l.tr(state.errorMessage!), onRetry: controller.initialize)
              else if (!ready)
                Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const CircularProgressIndicator(color: Colors.white),
                    const SizedBox(height: 12),
                    Text(l.tr('btStartingCamera'), style: const TextStyle(color: Colors.white70)),
                  ]),
                )
              else
                LayoutBuilder(builder: (context, c) {
                  // Show the WHOLE camera frame (contain, not cover) so the
                  // corner guides match the motion engine's analysis region
                  // (central 80% of the frame) exactly.
                  final ps = cam.value.previewSize;
                  final ar = ps == null ? 3 / 4 : ps.height / ps.width; // portrait w/h
                  var w = c.maxWidth;
                  var h = w / ar;
                  if (h > c.maxHeight) {
                    h = c.maxHeight;
                    w = h * ar;
                  }
                  return Center(
                    child: SizedBox(
                      width: w,
                      height: h,
                      child: Stack(fit: StackFit.expand, children: [
                        CameraPreview(cam),
                        IgnorePointer(child: CustomPaint(painter: _GuidePainter(_guideColor))),
                      ]),
                    ),
                  );
                }),
              Positioned(
                left: 10,
                right: 10,
                top: 10,
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  _StatusChip(
                    icon: state.sceneStatus == BoaSceneStatus.ok
                        ? Icons.videocam_rounded
                        : Icons.warning_amber_rounded,
                    label: l.scene(state.sceneStatus),
                    color: state.sceneStatus == BoaSceneStatus.ok
                        ? const Color(0xFF34D399)
                        : const Color(0xFFFBBF24),
                  ),
                  _NoiseChip(state: state),
                ]),
              ),
              if (state.isPlaying)
                _PlayingOverlay(
                  level: state.currentDbLevel,
                  sound: state.currentFrequency,
                  progress: state.playbackProgress,
                )
              else if (state.isAnalyzing)
                Center(child: _Pill(icon: null, text: l.tr('btChecking'), spinner: true))
              else if (showResult)
                Align(
                  alignment: Alignment.center,
                  child: _ResultFlash(response: last.response),
                ),
              if (ready && state.infantFramed)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 10,
                  child: _MovementMeter(level: state.liveMotion.level),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// While the sound plays: level, sound and a 3-second ring.
class _PlayingOverlay extends StatelessWidget {
  final BoaDbLevel level;
  final BoaFrequency sound;
  final double progress;
  const _PlayingOverlay({required this.level, required this.sound, required this.progress});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final voice = sound == BoaFrequency.voice;
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 138,
          height: 138,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: 0.55),
          ),
          child: Stack(alignment: Alignment.center, children: [
            SizedBox(
              width: 124,
              height: 124,
              child: CircularProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                strokeWidth: 6,
                color: const Color(0xFF60A5FA),
                backgroundColor: Colors.white24,
              ),
            ),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(voice ? Icons.record_voice_over_rounded : Icons.graphic_eq_rounded,
                  color: Colors.white, size: 22),
              Text('${level.value}',
                  style: const TextStyle(
                      color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800, height: 1.05)),
              Text('dB · ${l.tr(voice ? 'btSoundVoice' : 'btSoundTone')}',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ]),
        ),
        const SizedBox(height: 10),
        _Pill(icon: Icons.visibility_rounded, text: l.tr('btWatchBaby')),
      ]),
    );
  }
}

/// The answer just recorded, large, over the camera.
class _ResultFlash extends StatelessWidget {
  final BoaResponse response;
  const _ResultFlash({required this.response});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (icon, color, key) = _resultLook(response);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 12)],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: Colors.white, size: 26),
        const SizedBox(width: 8),
        Text(l.tr(key),
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}

(IconData, Color, String) _resultLook(BoaResponse r) => switch (r) {
      BoaResponse.responseDetected => (Icons.check_circle_rounded, AppColors.success, 'btResultReacted'),
      BoaResponse.noResponse => (Icons.cancel_rounded, AppColors.error, 'btResultNoReaction'),
      BoaResponse.uncertain => (Icons.help_rounded, AppColors.warning, 'btResultNotSure'),
    };

class _Pill extends StatelessWidget {
  final IconData? icon;
  final String text;
  final bool spinner;
  const _Pill({required this.icon, required this.text, this.spinner = false});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (spinner)
            const SizedBox(
                width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          else if (icon != null)
            Icon(icon, size: 18, color: Colors.white),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// Live movement of the baby compared with the reaction threshold (the line).
class _MovementMeter extends StatelessWidget {
  final double? level;
  const _MovementMeter({required this.level});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    const scale = 1.6; // the bar shows up to 1.6× the threshold
    final v = ((level ?? 0) / scale).clamp(0.0, 1.0);
    final above = (level ?? 0) >= 1.0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(children: [
        const Icon(Icons.waves_rounded, size: 16, color: Colors.white70),
        const SizedBox(width: 6),
        Text(l.tr('btMovement'), style: const TextStyle(color: Colors.white70, fontSize: 11)),
        const SizedBox(width: 10),
        Expanded(
          child: LayoutBuilder(builder: (context, c) {
            return SizedBox(
              height: 8,
              child: Stack(children: [
                Container(
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4)),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: c.maxWidth * v,
                  decoration: BoxDecoration(
                    color: above ? const Color(0xFFFBBF24) : const Color(0xFF34D399),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Positioned(
                  left: c.maxWidth / scale - 1,
                  top: 0,
                  bottom: 0,
                  child: Container(width: 2, color: Colors.white),
                ),
              ]),
            );
          }),
        ),
      ]),
    );
  }
}

class _GuidePainter extends CustomPainter {
  final Color color;
  _GuidePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    // Matches the engine's analysis region: central 80% × 80%.
    final r = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: size.width * 0.8,
      height: size.height * 0.8,
    );
    final p = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const l = 26.0;
    for (final c in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
      final dx = c.dx == r.left ? l : -l;
      final dy = c.dy == r.top ? l : -l;
      canvas.drawLine(c, c + Offset(dx, 0), p);
      canvas.drawLine(c, c + Offset(0, dy), p);
    }
  }

  @override
  bool shouldRepaint(covariant _GuidePainter old) => old.color != color;
}

class _StatusChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _StatusChip({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
        ]),
      );
}

class _NoiseChip extends StatelessWidget {
  final BoaState state;
  const _NoiseChip({required this.state});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final status = state.noiseStatus;
    if (status == null) {
      return _StatusChip(icon: Icons.mic_off_rounded, label: l.tr('btNoiseNa'), color: Colors.white54);
    }
    final color = switch (status) {
      BoaNoiseStatus.ideal => const Color(0xFF34D399),
      BoaNoiseStatus.acceptable => const Color(0xFF93C5FD),
      BoaNoiseStatus.noisy => const Color(0xFFFBBF24),
      BoaNoiseStatus.invalid => const Color(0xFFF87171),
    };
    return _StatusChip(
      icon: Icons.graphic_eq_rounded,
      label: '≈${state.noiseLevel!.round()} dB · ${l.noise(status)}',
      color: color,
    );
  }
}

class _CameraError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _CameraError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.videocam_off_rounded, color: Color(0xFFF87171), size: 44),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium.copyWith(color: Colors.white)),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(AppLocalizations.of(context).retry),
              style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
            ),
          ]),
        ),
      );
}

// ── Control sheet ────────────────────────────────────────────────────────────

class _ControlSheet extends StatelessWidget {
  final BoaController controller;
  final BoaState state;
  const _ControlSheet({required this.controller, required this.state});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 18, 16, 16 + bottom),
        child: !state.infantFramed
            ? _SetupCard(controller: controller, state: state)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SoundToggle(
                    selected: state.currentFrequency,
                    enabled: !state.isTrialInProgress,
                    onChanged: controller.selectSound,
                  ),
                  const SizedBox(height: 14),
                  _LevelButtons(controller: controller, state: state),
                  const SizedBox(height: 14),
                  ..._banners(l),
                  _StatusArea(controller: controller, state: state),
                  const SizedBox(height: 12),
                  _FinishBar(controller: controller, state: state),
                  TextButton(
                    onPressed: state.isTrialInProgress ? null : () => controller.confirmInfantFramed(false),
                    child: Text(l.tr('btRecheck')),
                  ),
                ],
              ),
      ),
    );
  }

  List<Widget> _banners(AppLocalizations l) {
    final out = <Widget>[];
    void add(String text, Color color, IconData icon) {
      out
        ..add(_Banner(text: text, color: color, icon: icon))
        ..add(const SizedBox(height: 10));
    }

    final status = state.statusOverride;
    if (status != null) {
      switch (status) {
        case 'btSoundFailed':
          add(l.tr(status), AppColors.error, Icons.volume_off_rounded);
        case 'btVoiceSelected':
          add(l.tr(status), AppColors.primary, Icons.record_voice_over_rounded);
        default:
          add(l.tr(status), AppColors.warning, Icons.info_outline_rounded);
      }
    }
    if (state.noiseStatus == BoaNoiseStatus.invalid) {
      add(l.tr('btTooLoud'), AppColors.error, Icons.hearing_disabled_rounded);
    }
    if (state.videoError != null) {
      add(l.tr(state.videoError!), AppColors.warning, Icons.videocam_off_outlined);
    }
    return out;
  }
}

/// Tone or voice ("ba ba ba") — what the level buttons play.
class _SoundToggle extends StatelessWidget {
  final BoaFrequency selected;
  final bool enabled;
  final ValueChanged<BoaFrequency> onChanged;
  const _SoundToggle({required this.selected, required this.enabled, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final voice = selected == BoaFrequency.voice;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l.tr('btSound').toUpperCase(),
          style: AppTextStyles.overline.copyWith(color: AppColors.textSecondary, letterSpacing: 1)),
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(children: [
          Expanded(
            child: _SoundOption(
              icon: Icons.graphic_eq_rounded,
              title: l.tr('btSoundTone'),
              subtitle: l.tr('btSoundToneSub'),
              selected: !voice,
              onTap: enabled ? () => onChanged(BoaProtocol.tone) : null,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SoundOption(
              icon: Icons.record_voice_over_rounded,
              title: l.tr('btSoundVoice'),
              subtitle: l.tr('btSoundVoiceSub'),
              selected: voice,
              onTap: enabled ? () => onChanged(BoaFrequency.voice) : null,
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _SoundOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;
  const _SoundOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.primary : AppColors.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: '$title, $subtitle',
      child: Material(
        color: selected ? AppColors.surface : Colors.transparent,
        elevation: selected ? 1.5 : 0,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(children: [
              Icon(icon, color: fg, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w800, color: fg)),
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary)),
                ]),
              ),
              if (selected) Icon(Icons.check_circle_rounded, color: fg, size: 18),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The three level buttons: press one to play its sound and watch the baby.
class _LevelButtons extends StatelessWidget {
  final BoaController controller;
  final BoaState state;
  const _LevelButtons({required this.controller, required this.state});

  @override
  Widget build(BuildContext context) {
    final levels = state.levels;
    final suggested = state.trials.isEmpty ? BoaDbLevel.db70 : state.suggestion?.$1;
    return Row(children: [
      for (final (i, level) in const [BoaDbLevel.db70, BoaDbLevel.db45, BoaDbLevel.db90].indexed) ...[
        if (i > 0) const SizedBox(width: 10),
        Expanded(
          child: _LevelButton(
            level: level,
            summary: levels[level] ?? BoaLevelSummary.empty,
            suggested: suggested == level,
            playing: (state.isPlaying || state.isAnalyzing) && state.currentDbLevel == level,
            waiting: state.needsAnswer && state.currentDbLevel == level,
            enabled: state.canPlay,
            settleSecondsLeft: state.settleSecondsLeft,
            onTap: () => controller.playLevel(level),
          ),
        ),
      ],
    ]);
  }
}

class _LevelButton extends StatelessWidget {
  final BoaDbLevel level;
  final BoaLevelSummary summary;
  final bool suggested;
  final bool playing;

  /// The camera could not tell — the person's answer for this level is due.
  final bool waiting;
  final bool enabled;
  final int settleSecondsLeft;
  final VoidCallback onTap;

  const _LevelButton({
    required this.level,
    required this.summary,
    required this.suggested,
    required this.playing,
    required this.waiting,
    required this.enabled,
    required this.settleSecondsLeft,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tag = l.tr(switch (level) {
      BoaDbLevel.db70 => 'btLevelTag70',
      BoaDbLevel.db45 => 'btLevelTag45',
      BoaDbLevel.db90 => 'btLevelTag90',
    });
    final fg = playing ? Colors.white : AppColors.textPrimary;
    final border = playing
        ? AppColors.primary
        : (suggested ? AppColors.primary : AppColors.border);

    final button = Material(
      color: playing ? AppColors.primary : AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: enabled
            ? () {
                HapticFeedback.mediumImpact();
                onTap();
              }
            : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 124),
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border, width: suggested || playing ? 2.2 : 1.2),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('${level.value}',
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: fg, height: 1.0)),
                const SizedBox(width: 2),
                Text('dB', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg)),
              ],
            ),
            const SizedBox(height: 2),
            Text(tag,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption.copyWith(
                    color: playing ? Colors.white70 : AppColors.textSecondary, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            if (playing)
              const SizedBox(
                  width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
            else if (waiting)
              const _WaitingChip()
            else
              _ResultChip(summary: summary),
          ]),
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: '${level.value} dB, $tag',
      child: Stack(clipBehavior: Clip.none, children: [
        Opacity(opacity: enabled || playing || waiting ? 1 : 0.55, child: button),
        if (suggested && !playing)
          Positioned(
            top: -9,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(8)),
                child: Text(l.tr('btNextTag'),
                    style: const TextStyle(
                        color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.6)),
              ),
            ),
          ),
        if (settleSecondsLeft > 0 && !playing)
          Positioned(
            top: 6,
            right: 8,
            child: Text('$settleSecondsLeft',
                style: AppTextStyles.caption.copyWith(color: AppColors.textHint, fontWeight: FontWeight.w800)),
          ),
      ]),
    );
  }
}

/// The person's answer for the sound just played is due (below).
class _WaitingChip extends StatelessWidget {
  const _WaitingChip();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.arrow_downward_rounded, size: 13, color: AppColors.warning),
          const SizedBox(width: 3),
          Flexible(
            child: Text(AppLocalizations.of(context).tr('btChipAnswer'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.warning, fontSize: 11, fontWeight: FontWeight.w700)),
          ),
        ]),
      );
}

/// What happened at a level so far.
class _ResultChip extends StatelessWidget {
  final BoaLevelSummary summary;
  const _ResultChip({required this.summary});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (IconData icon, Color color, String key) = summary.heard
        ? (Icons.check_circle_rounded, AppColors.success, 'btChipReacted')
        : summary.notHeard
            ? (Icons.cancel_rounded, AppColors.error, 'btChipNoReaction')
            : summary.voiceNext
                ? (Icons.record_voice_over_rounded, AppColors.warning, 'btChipTryVoice')
                : summary.open
                    ? (Icons.help_rounded, AppColors.warning, 'btChipNotSure')
                    : (Icons.radio_button_unchecked_rounded, AppColors.textHint, 'btChipNotPlayed');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 3),
        Flexible(
          child: Text(l.tr(key),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

/// One card that says what is happening now.
class _StatusArea extends StatelessWidget {
  final BoaController controller;
  final BoaState state;
  const _StatusArea({required this.controller, required this.state});

  String _soundName(AppLocalizations l, BoaFrequency f) =>
      l.tr(f == BoaFrequency.voice ? 'btSoundVoice' : 'btSoundTone');

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    if (state.phase == BoaTestPhase.finalizing) {
      return _Card(
        color: AppColors.primary,
        leading: const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.6)),
        title: l.tr('btFinishingTitle'),
        body: l.tr('btFinishingBody'),
      );
    }
    if (state.isPlaying) {
      return _Card(
        color: AppColors.primary,
        leading: const Icon(Icons.volume_up_rounded, color: AppColors.primary, size: 28),
        title: l.tr('btPlayingLine', {
          'level': state.currentDbLevel.value,
          'sound': _soundName(l, state.currentFrequency),
        }),
        body: l.tr('btWatchBaby'),
        progress: state.playbackProgress,
      );
    }
    if (state.isAnalyzing) {
      return _Card(
        color: AppColors.primary,
        leading: const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.6)),
        title: l.tr('btChecking'),
      );
    }
    if (state.needsAnswer) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Card(
          color: AppColors.warning,
          leading: const Icon(Icons.help_outline_rounded, color: AppColors.warning, size: 28),
          title: l.tr('btAutoUnsure'),
        ),
        const SizedBox(height: 10),
        BoaResponseButtons(onResponse: controller.recordResponse),
      ]);
    }
    final last = state.trials.isEmpty ? null : state.trials.last;
    if (last == null) {
      return _Card(
        color: AppColors.primary,
        leading: const Icon(Icons.touch_app_rounded, color: AppColors.primary, size: 28),
        title: l.tr('btPressToStart'),
        body: controller.videoConsent ? l.tr('btVideoStartsNote') : null,
      );
    }

    final (icon, color, key) = _resultLook(last.response);
    final a = last.analysis;
    final details = [
      '${last.dbLevel.value} dB · ${_soundName(l, last.frequency)}',
      l.tr(last.decidedBy == BoaDecider.app ? 'btAutoTitle' : 'btByYou'),
      if (a != null && a.verdict == BoaAiVerdict.response && last.response == BoaResponse.responseDetected)
        '${l.responseType(a.responseType)}${a.latencyMs != null ? ' · ${a.latencyMs} ms' : ''}',
    ].join(' · ');
    return _Card(
      color: color,
      leading: Icon(icon, color: color, size: 30),
      title: l.tr(key),
      body: details,
      trailing: TextButton(
        onPressed: () => _askChange(context),
        child: Text(l.tr('btChangeAnswer')),
      ),
      footer: state.settleSecondsLeft > 0
          ? Row(children: [
              const Icon(Icons.hourglass_top_rounded, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Text(l.tr('btSettleLine', {'n': state.settleSecondsLeft}),
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
            ])
          : null,
    );
  }

  Future<void> _askChange(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final answer = await showModalBottomSheet<BoaResponse>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(l.tr('btChangeTitle'), style: AppTextStyles.h3),
            const SizedBox(height: 12),
            BoaResponseButtons(onResponse: (r) => Navigator.pop(ctx, r)),
          ]),
        ),
      ),
    );
    if (answer != null) controller.changeLastAnswer(answer);
  }
}

class _Card extends StatelessWidget {
  final Color color;
  final Widget leading;
  final String title;
  final String? body;
  final Widget? trailing;
  final Widget? footer;
  final double? progress;
  const _Card({
    required this.color,
    required this.leading,
    required this.title,
    this.body,
    this.trailing,
    this.footer,
    this.progress,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title,
                    style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                if (body != null) ...[
                  const SizedBox(height: 2),
                  Text(body!, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                ],
              ]),
            ),
            if (trailing != null) trailing!,
          ]),
          if (progress != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress!.clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: AppColors.border,
                color: color,
              ),
            ),
          ],
          if (footer != null) ...[const SizedBox(height: 8), footer!],
        ]),
      );
}

/// The suggested next sound, or the button to see the result.
class _FinishBar extends StatelessWidget {
  final BoaController controller;
  final BoaState state;
  const _FinishBar({required this.controller, required this.state});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (state.trials.isEmpty || state.isTrialInProgress) return const SizedBox.shrink();
    if (state.readyOutcome != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l.tr('btResultReady'),
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        SizedBox(
          height: 54,
          child: ElevatedButton.icon(
            onPressed: state.isTrialInProgress ? null : controller.finishTest,
            icon: const Icon(Icons.assignment_turned_in_rounded),
            label: Text(l.tr('btSeeResult')),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              foregroundColor: Colors.white,
              textStyle: AppTextStyles.button.copyWith(fontSize: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      ]);
    }
    final next = state.suggestion;
    if (next == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        const Icon(Icons.lightbulb_outline_rounded, color: AppColors.primaryDark, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            l.tr('btNextLine', {
              'level': next.$1.value,
              'sound': l.tr(next.$2 == BoaFrequency.voice ? 'btSoundVoice' : 'btSoundTone'),
            }),
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.primaryDark, fontWeight: FontWeight.w700),
          ),
        ),
      ]),
    );
  }
}

class _Banner extends StatelessWidget {
  final String text;
  final Color color;
  final IconData icon;
  const _Banner({required this.text, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
              child: Text(text, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary))),
        ]),
      );
}

class _SetupCard extends StatelessWidget {
  final BoaController controller;
  final BoaState state;
  const _SetupCard({required this.controller, required this.state});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final sceneOk = state.sceneStatus == BoaSceneStatus.ok;
    final noise = state.noiseStatus;
    final noiseOk = noise == null || noise == BoaNoiseStatus.ideal || noise == BoaNoiseStatus.acceptable;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l.tr('btSetupTitle'),
          style: AppTextStyles.subheading1.copyWith(color: AppColors.textPrimary)),
      const SizedBox(height: 10),
      _CheckRow(
        ok: sceneOk,
        title: l.tr('btSetupFrame'),
        detail: sceneOk ? l.tr('btSetupFrameOk') : l.scene(state.sceneStatus),
      ),
      _CheckRow(
        ok: true,
        neutral: true,
        title: l.tr('btSetupStand'),
        detail: l.tr('btSetupStandHint'),
      ),
      _CheckRow(
        ok: noiseOk,
        title: l.tr('wzQuiet'),
        detail: state.noiseLevel == null
            ? l.tr(state.noiseError ?? 'btNoiseUnavailable')
            : l.tr('btNoiseAim', {'n': state.noiseLevel!.round()}),
      ),
      _CheckRow(
        ok: true,
        neutral: true,
        title: l.tr('btSetupCalm'),
        detail: l.tr('btSetupCalmHint'),
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 54,
        child: ElevatedButton.icon(
          onPressed: state.isCameraInitialized ? () => controller.confirmInfantFramed() : null,
          icon: const Icon(Icons.check_rounded),
          label: Text(l.tr('btFramedContinue')),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
    ]);
  }
}

class _CheckRow extends StatelessWidget {
  final bool ok;
  final bool neutral;
  final String title;
  final String detail;
  const _CheckRow({required this.ok, required this.title, required this.detail, this.neutral = false});

  @override
  Widget build(BuildContext context) {
    final color = neutral
        ? AppColors.textSecondary
        : (ok ? AppColors.success : const Color(0xFFB45309));
    final icon = neutral
        ? Icons.radio_button_unchecked_rounded
        : (ok ? Icons.check_circle_rounded : Icons.error_outline_rounded);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: AppTextStyles.bodyMedium
                    .copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            Text(detail, style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary)),
          ]),
        ),
      ]),
    );
  }
}
