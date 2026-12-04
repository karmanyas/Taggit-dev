import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:taggit/core/error/result.dart';
import 'package:taggit/core/extensions/context_extensions.dart';
import 'package:taggit/core/theme/app_tokens.dart';
import 'package:taggit/features/devices/domain/qr_payload_parser.dart';
import 'package:taggit/features/devices/domain/repositories/device_repository.dart';
import 'package:taggit/features/devices/presentation/controllers/devices_controller.dart';
import 'package:taggit/features/devices/presentation/widgets/name_taggit_sheet.dart';
import 'package:taggit/features/devices/presentation/widgets/tag_link_sheet.dart';
import 'package:taggit/features/permissions/permissions_providers.dart';

/// Scans the QR code / barcode on a TAGGIT, asks for a name, registers it
/// and returns to My TAGGITs, where Bluetooth monitoring picks it up.
class AddTaggitPage extends ConsumerStatefulWidget {
  const AddTaggitPage({super.key});

  @override
  ConsumerState<AddTaggitPage> createState() => _AddTaggitPageState();
}

class _AddTaggitPageState extends ConsumerState<AddTaggitPage> {
  final _scanner = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _handling = false;
  bool _torchOn = false;

  @override
  void dispose() {
    unawaited(_scanner.dispose());
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handling) return;
    final raw = capture.barcodes
        .map((b) => b.rawValue)
        .whereType<String>()
        .firstOrNull;
    if (raw == null) return;
    _handling = true;
    await _scanner.stop();
    await _handleCode(raw);
  }

  Future<void> _handleCode(String raw) async {
    final l10n = context.l10n;
    final tag = QrPayloadParser.parse(raw);
    if (tag == null) {
      context.showSnackBar(l10n.notATaggitCode, isError: true);
      return _resume();
    }

    // Find it by radio and read its battery and model before naming it.
    final proceed = await showConnectTaggitSheet(context, tag);
    if (!mounted) return;
    if (proceed != true) return _resume();

    final name = await showNameTaggitSheet(
      context,
      initialName: tag.suggestedName,
    );
    if (!mounted) return;
    if (name == null) return _resume();

    final result = await ref
        .read(devicesControllerProvider.notifier)
        .register(tag, name);
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        context
          ..showSnackBar(l10n.taggitAdded(value.name))
          ..pop();
      case Err(:final failure):
        context.showSnackBar(switch (failure.code) {
          DeviceErrors.alreadyAdded => l10n.taggitAlreadyAdded,
          DeviceErrors.ownedByAnotherAccount =>
            l10n.taggitOwnedByAnotherAccount,
          _ => failure.message,
        }, isError: true);
        await _resume();
    }
  }

  Future<void> _resume() async {
    _handling = false;
    if (mounted) await _scanner.start();
  }

  Future<void> _enterManually() async {
    _handling = true;
    await _scanner.stop();
    if (!mounted) return;
    final code = await showDialog<String>(
      context: context,
      builder: (context) => const _ManualCodeDialog(),
    );
    if (!mounted) return;
    if (code == null || code.trim().isEmpty) return _resume();
    await _handleCode(code);
  }

  Future<void> _toggleTorch() async {
    await _scanner.toggleTorch();
    if (mounted) setState(() => _torchOn = !_torchOn);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            MobileScanner(
              controller: _scanner,
              onDetect: _onDetect,
              errorBuilder: (context, error) => _ScannerError(
                error: error,
                onOpenSettings: () =>
                    ref.read(permissionServiceProvider).openSettings(),
              ),
            ),
            const _ScanFrameOverlay(),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: l10n.close,
                          onPressed: () => context.pop(),
                          icon: const Icon(Icons.close, color: Colors.white),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            l10n.scanTitle,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.torch,
                          onPressed: _toggleTorch,
                          icon: Icon(
                            _torchOn ? Icons.flash_on : Icons.flash_off,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xxl,
                    ),
                    child: Text(
                      l10n.scanHint,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextButton(
                    key: const Key('scan.manual'),
                    onPressed: _enterManually,
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    child: Text(l10n.enterCodeManually),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Darkened camera view with a clear square and red corner brackets.
class _ScanFrameOverlay extends StatelessWidget {
  const _ScanFrameOverlay();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, c) {
          final side = (c.maxWidth * 0.68).clamp(200.0, 320.0);
          final rect = Rect.fromCenter(
            center: Offset(c.maxWidth / 2, c.maxHeight * 0.45),
            width: side,
            height: side,
          );
          return CustomPaint(painter: _FramePainter(rect), size: c.biggest);
        },
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  const _FramePainter(this.window);

  final Rect window;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(window, const Radius.circular(24));
    final mask = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(rrect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
      mask,
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );

    final corner = Paint()
      ..color = TaggitColors.red
      ..strokeWidth = 5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const len = 34.0;
    final r = window;
    for (final (origin, dx, dy) in [
      (r.topLeft, 1.0, 1.0),
      (r.topRight, -1.0, 1.0),
      (r.bottomLeft, 1.0, -1.0),
      (r.bottomRight, -1.0, -1.0),
    ]) {
      canvas
        ..drawLine(origin, origin.translate(len * dx, 0), corner)
        ..drawLine(origin, origin.translate(0, len * dy), corner);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.window != window;
}

class _ScannerError extends StatelessWidget {
  const _ScannerError({required this.error, required this.onOpenSettings});

  final MobileScannerException error;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography, color: Colors.white, size: 48),
              const SizedBox(height: AppSpacing.lg),
              Text(
                denied ? l10n.cameraDenied : l10n.cameraUnavailable,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
              if (denied) ...[
                const SizedBox(height: AppSpacing.lg),
                TextButton(
                  onPressed: onOpenSettings,
                  child: Text(l10n.openSettings),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ManualCodeDialog extends StatefulWidget {
  const _ManualCodeDialog();

  @override
  State<_ManualCodeDialog> createState() => _ManualCodeDialogState();
}

class _ManualCodeDialogState extends State<_ManualCodeDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.enterCodeManually),
      content: TextField(
        key: const Key('manualCode.field'),
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(hintText: l10n.manualCodeHint),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(
            foregroundColor: TaggitColors.textSecondary,
          ),
          child: Text(l10n.cancel),
        ),
        TextButton(
          key: const Key('manualCode.ok'),
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(l10n.continueButton),
        ),
      ],
    );
  }
}
