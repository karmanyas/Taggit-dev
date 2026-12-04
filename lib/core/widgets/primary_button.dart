import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/theme/app_tokens.dart';

/// Black full-width call to action ("Continue", "Verify", "Allow permissions").
/// Grey and inert while [onPressed] is null or [isLoading] is true.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.height = 56,
    this.radius = AppRadius.lg,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: isLoading ? null : onPressed,
      style: FilledButton.styleFrom(
        minimumSize: Size.fromHeight(height),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
      child: isLoading
          ? const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: TaggitColors.textSecondary,
              ),
            )
          : Text(label),
    );
  }
}

/// Red action with the scan icon ("Add TAGGIT").
class AccentButton extends StatelessWidget {
  const AccentButton({
    required this.label,
    required this.onPressed,
    this.icon = Icons.crop_free,
    this.elevated = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData icon;

  /// Adds the floating shadow used when the button floats over content.
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final button = FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 28),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: TaggitColors.red,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 58),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl + 2),
        textStyle: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        elevation: elevated ? 6 : 0,
        shadowColor: TaggitColors.red.withValues(alpha: 0.45),
      ),
    );
    return button;
  }
}
