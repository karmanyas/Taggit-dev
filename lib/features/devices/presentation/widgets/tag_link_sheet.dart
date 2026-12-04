import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/extensions/context_extensions.dart';
import 'package:taggit/core/theme/app_tokens.dart';
import 'package:taggit/core/widgets/primary_button.dart';
import 'package:taggit/features/devices/data/ble/tag_link.dart';
import 'package:taggit/features/devices/devices_providers.dart';
import 'package:taggit/features/devices/domain/entities/taggit_device.dart';
import 'package:taggit/features/devices/domain/tag_info.dart';
import 'package:taggit/features/devices/presentation/formatting.dart';

/// Adding a TAGGIT: finds it by radio and connects to read its battery and
/// model. Returns true to go on (connected, or "Add anyway"), null if the
/// sheet was dismissed.
Future<bool?> showConnectTaggitSheet(BuildContext context, TagIdentity tag) =>
    _show(
      context,
      _TagLinkSheet(tagId: tag.id, name: tag.suggestedName, adding: true),
    );

/// From a TAGGIT's menu: shows what it reported last and reconnects to
/// refresh it.
Future<void> showTagInfoSheet(BuildContext context, TaggitDevice device) =>
    _show(
      context,
      _TagLinkSheet(tagId: device.id, name: device.name, adding: false),
    );

Future<bool?> _show(BuildContext context, Widget sheet) =>
    showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: TaggitColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.xxl),
        ),
      ),
      builder: (_) => sheet,
    );

enum _Phase { searching, connecting, connected, failed }

class _TagLinkSheet extends ConsumerStatefulWidget {
  const _TagLinkSheet({required this.tagId, required this.adding, this.name});

  final String tagId;
  final String? name;

  /// Part of adding a TAGGIT (offers "Add anyway") rather than its info.
  final bool adding;

  @override
  ConsumerState<_TagLinkSheet> createState() => _TagLinkSheetState();
}

class _TagLinkSheetState extends ConsumerState<_TagLinkSheet> {
  _Phase _phase = _Phase.searching;
  TagLinkError? _error;
  TagInfo? _info;

  @override
  void initState() {
    super.initState();
    _info = ref.read(tagLinkProvider).lastInfo(widget.tagId);
    unawaited(_connect());
  }

  Future<void> _connect() async {
    setState(() {
      _phase = _Phase.searching;
      _error = null;
    });
    final link = ref.read(tagLinkProvider);
    try {
      final deviceId = await link.find(widget.tagId);
      if (!mounted) return;
      if (deviceId == null) {
        throw const TagLinkException(TagLinkError.notFound);
      }
      setState(() => _phase = _Phase.connecting);
      final info = await link.readInfo(widget.tagId, deviceId: deviceId);
      if (!mounted) return;
      setState(() {
        _info = info;
        _phase = _Phase.connected;
      });
    } on TagLinkException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.error;
        _phase = _Phase.failed;
      });
    }
  }

  /// Heard nearby, even if reading its details failed.
  bool get _found =>
      _phase == _Phase.connected ||
      (_phase == _Phase.failed && _error == TagLinkError.connectionFailed);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final busy = _phase == _Phase.searching || _phase == _Phase.connecting;
    final info = _info;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.adding ? l10n.connectTaggitTitle : (widget.name ?? ''),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.lg),
          _Status(phase: _phase, error: _error, name: widget.name),
          if (info != null) ...[
            const SizedBox(height: AppSpacing.lg),
            _InfoRows(info: info),
          ],
          const SizedBox(height: AppSpacing.xl),
          if (widget.adding && _found)
            PrimaryButton(
              key: const Key('tagSheet.continue'),
              label: l10n.continueButton,
              onPressed: () => Navigator.pop(context, true),
            )
          else if (_phase == _Phase.failed)
            PrimaryButton(
              key: const Key('tagSheet.retry'),
              label: l10n.tryAgain,
              onPressed: _connect,
            ),
          if (widget.adding && !_found)
            TextButton(
              key: const Key('tagSheet.addAnyway'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.addAnyway),
            ),
          if (!widget.adding && !busy)
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.close),
            ),
        ],
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.phase, required this.error, this.name});

  final _Phase phase;
  final TagLinkError? error;
  final String? name;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (Widget icon, String text) = switch ((phase, error)) {
      (_Phase.searching, _) => (
        const _Spinner(),
        l10n.tagSearching(name ?? l10n.yourTaggit),
      ),
      (_Phase.connecting, _) => (const _Spinner(), l10n.tagReading),
      (_Phase.connected, _) => (
        const Icon(Icons.bluetooth_connected, color: TaggitColors.nearby),
        l10n.tagConnected,
      ),
      (_, TagLinkError.connectionFailed) => (
        const Icon(Icons.bluetooth, color: TaggitColors.nearby),
        l10n.tagFoundNoDetails,
      ),
      (_, TagLinkError.bluetoothOff) => (
        const Icon(Icons.bluetooth_disabled, color: TaggitColors.red),
        l10n.tagBluetoothOff,
      ),
      _ => (
        const Icon(Icons.bluetooth_searching, color: TaggitColors.red),
        l10n.tagNotFound,
      ),
    };
    return Row(
      key: Key('tagSheet.status.${error?.name ?? phase.name}'),
      children: [
        SizedBox(width: 28, child: Center(child: icon)),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 15.5, color: TaggitColors.ink),
          ),
        ),
      ],
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: 22,
    child: CircularProgressIndicator(strokeWidth: 2.5),
  );
}

class _InfoRows extends StatelessWidget {
  const _InfoRows({required this.info});

  final TagInfo info;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final battery = info.batteryPercent;
    final rows = [
      if (battery != null)
        (
          battery <= 20 ? Icons.battery_alert : Icons.battery_std,
          l10n.batteryLabel,
          l10n.batteryValue(battery),
        ),
      if (info.model case final model?)
        (Icons.sell_outlined, l10n.modelLabel, model),
      if (info.manufacturer case final maker?)
        (Icons.factory_outlined, l10n.makerLabel, maker),
      if (info.firmware case final firmware?)
        (Icons.memory, l10n.firmwareLabel, firmware),
      (
        Icons.schedule,
        l10n.checkedLabel,
        formatLastSeen(l10n, info.checkedAt, DateTime.now()),
      ),
    ];
    return Container(
      key: const Key('tagSheet.info'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: TaggitColors.background,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        children: [
          for (final (icon, label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: TaggitColors.textSecondary),
                  const SizedBox(width: AppSpacing.md),
                  Text(
                    label,
                    style: const TextStyle(color: TaggitColors.textSecondary),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
