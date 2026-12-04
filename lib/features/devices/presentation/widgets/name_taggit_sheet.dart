import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/extensions/context_extensions.dart';
import 'package:taggit/core/theme/app_tokens.dart';
import 'package:taggit/core/widgets/primary_button.dart';

/// Bottom sheet asking for a TAGGIT's name. Returns the trimmed name, or
/// `null` if dismissed.
Future<String?> showNameTaggitSheet(
  BuildContext context, {
  String? title,
  String? initialName,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: TaggitColors.surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
  ),
  builder: (context) => _NameSheet(
    title: title ?? context.l10n.nameTaggitTitle,
    initialName: initialName,
  ),
);

class _NameSheet extends StatefulWidget {
  const _NameSheet({required this.title, this.initialName});

  final String title;
  final String? initialName;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  static const maxLength = 24;
  late final _controller = TextEditingController(text: widget.initialName);

  String get _name => _controller.text.trim();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (_name.isNotEmpty) Navigator.pop(context, _name);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.title,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            l10n.nameTaggitHint,
            style: const TextStyle(
              fontSize: 15,
              color: TaggitColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            key: const Key('nameSheet.field'),
            controller: _controller,
            autofocus: true,
            maxLength: maxLength,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(
              hintText: l10n.nameTaggitPlaceholder,
              counterText: '',
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            key: const Key('nameSheet.save'),
            label: l10n.save,
            onPressed: _name.isEmpty ? null : _save,
          ),
        ],
      ),
    );
  }
}
