import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/extensions/context_extensions.dart';
import 'package:taggit/core/logging/app_logger.dart';
import 'package:taggit/core/theme/app_tokens.dart';
import 'package:taggit/core/widgets/primary_button.dart';
import 'package:taggit/features/devices/devices_providers.dart';
import 'package:taggit/features/devices/domain/entities/taggit_device.dart';
import 'package:taggit/features/devices/presentation/controllers/distance_calibration_controller.dart';

/// Measures what this phone hears from [device] at exactly 1 m and uses it
/// for that TAGGIT's distance from then on.
Future<void> showCalibrateDistanceSheet(
  BuildContext context,
  TaggitDevice device,
) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  backgroundColor: TaggitColors.surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
  ),
  builder: (_) => _CalibrateSheet(device: device),
);

enum _Phase { intro, measuring, done, failed }

class _CalibrateSheet extends ConsumerStatefulWidget {
  const _CalibrateSheet({required this.device});

  final TaggitDevice device;

  @override
  ConsumerState<_CalibrateSheet> createState() => _CalibrateSheetState();
}

class _CalibrateSheetState extends ConsumerState<_CalibrateSheet> {
  static const _duration = Duration(seconds: 15);

  _Phase _phase = _Phase.intro;
  int _count = 0;
  double? _result;

  Future<void> _start() async {
    setState(() {
      _phase = _Phase.measuring;
      _count = 0;
    });
    double? rssi;
    try {
      rssi = await ref
          .read(distanceCalibratorProvider)
          .measure(
            widget.device.id,
            duration: _duration,
            onSample: (count) {
              if (mounted) setState(() => _count = count);
            },
          );
    } on Object catch (e) {
      AppLogger.warning('Calibration failed', tag: 'ble', error: e);
    }
    if (!mounted) return;
    if (rssi == null) {
      setState(() => _phase = _Phase.failed);
      return;
    }
    await ref
        .read(distanceCalibrationProvider.notifier)
        .save(widget.device.id, rssi);
    if (!mounted) return;
    setState(() {
      _result = rssi;
      _phase = _Phase.done;
    });
  }

  Future<void> _reset() async {
    await ref
        .read(distanceCalibrationProvider.notifier)
        .reset(widget.device.id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = widget.device.name;
    final current = ref.watch(distanceCalibrationProvider)[widget.device.id];

    final List<Widget> body = switch (_phase) {
      _Phase.intro => [
        Text(l10n.calibrateIntro(name), style: _bodyStyle),
        if (current != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            l10n.calibrateCurrent(current.round()),
            key: const Key('calibrate.current'),
            style: const TextStyle(color: TaggitColors.textSecondary),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          key: const Key('calibrate.start'),
          label: l10n.calibrateStart,
          onPressed: _start,
        ),
        if (current != null)
          TextButton(
            key: const Key('calibrate.reset'),
            onPressed: _reset,
            child: Text(l10n.calibrateReset),
          ),
      ],
      _Phase.measuring => [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: _duration,
          builder: (_, progress, _) => LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          l10n.calibrateMeasuring(_count),
          key: const Key('calibrate.measuring'),
          style: _bodyStyle,
        ),
      ],
      _Phase.done => [
        Row(
          children: [
            const Icon(Icons.check_circle, color: TaggitColors.nearby),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                l10n.calibrateDone(name, _result!.round()),
                key: const Key('calibrate.done'),
                style: _bodyStyle,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          label: l10n.done,
          onPressed: () => Navigator.pop(context),
        ),
      ],
      _Phase.failed => [
        Text(
          l10n.calibrateFailed(name),
          key: const Key('calibrate.failed'),
          style: _bodyStyle,
        ),
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(label: l10n.tryAgain, onPressed: _start),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.close),
        ),
      ],
    };

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.calibrateDistance,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.lg),
          ...body,
        ],
      ),
    );
  }

  static const _bodyStyle = TextStyle(fontSize: 15.5, color: TaggitColors.ink);
}
