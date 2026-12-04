import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/di/core_providers.dart';
import 'package:taggit/core/error/failure.dart';
import 'package:taggit/core/error/result.dart';
import 'package:taggit/core/extensions/context_extensions.dart';
import 'package:taggit/core/network/api_error_codes.dart';
import 'package:taggit/core/theme/app_tokens.dart';
import 'package:taggit/core/utils/external_links.dart';
import 'package:taggit/core/utils/validators.dart';
import 'package:taggit/core/widgets/primary_button.dart';
import 'package:taggit/core/widgets/taggit_logo.dart';
import 'package:taggit/features/auth/domain/entities/auth_state.dart';
import 'package:taggit/features/auth/presentation/controllers/auth_controller.dart';
import 'package:taggit/features/auth/presentation/widgets/login_hero_background.dart';

enum _Step { email, code }

/// Passwordless sign-in: enter email -> receive 6-digit code -> verify.
/// Successful verification needs no navigation here; the router reacts to
/// the auth state.
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  static final _sixDigits = RegExp(r'^\d{6}$');

  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _codeFocus = FocusNode();
  _Step _step = _Step.email;
  bool _busy = false;

  bool get _emailValid => Validators.isEmail(_emailController.text);
  bool get _codeValid => _sixDigits.hasMatch(_codeController.text);
  String get _email => _emailController.text.trim();

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  Future<void> _requestCode() async {
    if (_busy || !_emailValid) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final result = await ref
        .read(authControllerProvider.notifier)
        .requestOtp(_email);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case Ok():
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        _codeController.clear();
        setState(() => _step = _Step.code);
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _codeFocus.requestFocus(),
        );
      case Err(:final failure):
        context.showSnackBar(_describe(failure), isError: true);
    }
  }

  /// Sign-in errors the API identifies by `code` get the app's own wording.
  String _describe(Failure failure) {
    final l10n = context.l10n;
    return switch (failure.code) {
      ApiErrorCodes.invalidCode => l10n.errorInvalidCode,
      ApiErrorCodes.codeExpired => l10n.errorCodeExpired,
      ApiErrorCodes.tooManyAttempts => l10n.errorTooManyAttempts,
      ApiErrorCodes.rateLimited => l10n.errorRateLimited,
      _ => failure.message,
    };
  }

  Future<void> _verify() async {
    if (_busy || !_codeValid) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final result = await ref
        .read(authControllerProvider.notifier)
        .verifyOtp(email: _email, code: _codeController.text);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case Ok():
        // Snackbars outlive routes; don't let a stale "wrong code" error
        // cover the next screen's button.
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      case Err(:final failure):
        context.showSnackBar(_describe(failure), isError: true);
    }
  }

  void _changeEmail() {
    _codeController.clear();
    setState(() => _step = _Step.email);
  }

  @override
  Widget build(BuildContext context) {
    final sessionExpired = switch (ref.watch(authControllerProvider).value) {
      Unauthenticated(sessionExpired: true) => true,
      _ => false,
    };

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: TaggitColors.backgroundAuth,
        body: Stack(
          children: [
            const Positioned.fill(child: LoginHeroBackground()),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppBreakpoints.contentMaxWidth,
                  ),
                  child: CustomScrollView(
                    slivers: [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xl,
                          ),
                          child: Column(
                            children: [
                              const SizedBox(height: AppSpacing.xxxl),
                              const TaggitLogo(height: 40),
                              const SizedBox(height: AppSpacing.xxxl - 8),
                              const _Headline(),
                              const Spacer(),
                              const SizedBox(height: AppSpacing.xl),
                              if (sessionExpired && _step == _Step.email)
                                _Notice(text: context.l10n.sessionExpired),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 250),
                                child: _step == _Step.email
                                    ? _EmailStep(
                                        key: const ValueKey('email-step'),
                                        controller: _emailController,
                                        busy: _busy,
                                        canContinue: _emailValid,
                                        onChanged: () => setState(() {}),
                                        onContinue: _requestCode,
                                      )
                                    : _CodeStep(
                                        key: const ValueKey('code-step'),
                                        email: _email,
                                        controller: _codeController,
                                        focusNode: _codeFocus,
                                        busy: _busy,
                                        canVerify: _codeValid,
                                        onChanged: () => setState(() {}),
                                        onVerify: _verify,
                                        onChangeEmail: _changeEmail,
                                      ),
                              ),
                              const SizedBox(height: AppSpacing.lg),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 280),
          child: Text.rich(
            TextSpan(
              text: l10n.loginHeadline,
              children: const [
                TextSpan(
                  text: '.',
                  style: TextStyle(color: TaggitColors.red),
                ),
              ],
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 31,
              fontWeight: FontWeight.w800,
              height: 1.2,
              color: TaggitColors.ink,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          l10n.loginSubheadline,
          style: const TextStyle(
            fontSize: 16,
            color: TaggitColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _EmailStep extends ConsumerWidget {
  const _EmailStep({
    required this.controller,
    required this.busy,
    required this.canContinue,
    required this.onChanged,
    required this.onContinue,
    super.key,
  });

  final TextEditingController controller;
  final bool busy;
  final bool canContinue;
  final VoidCallback onChanged;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final privacyUrl = ref.watch(appConfigProvider).privacyPolicyUrl;
    const footer = TextStyle(
      fontSize: 15,
      height: 1.4,
      color: TaggitColors.textSecondary,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg + 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: TextField(
              key: const Key('login.email'),
              controller: controller,
              enabled: !busy,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.go,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              onChanged: (_) => onChanged(),
              onSubmitted: (_) => onContinue(),
              style: const TextStyle(fontSize: 18, color: TaggitColors.ink),
              decoration: InputDecoration(
                hintText: l10n.emailHint,
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(left: 22, right: 14),
                  child: Icon(Icons.mail, color: TaggitColors.ink, size: 26),
                ),
                prefixIconConstraints: const BoxConstraints(),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            key: const Key('login.continue'),
            label: l10n.continueButton,
            isLoading: busy,
            onPressed: canContinue ? onContinue : null,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(l10n.otpExplainer, textAlign: TextAlign.center, style: footer),
          const SizedBox(height: AppSpacing.md),
          Text(l10n.termsPrefix, textAlign: TextAlign.center, style: footer),
          TextButton(
            onPressed: () => openExternalLink(context, privacyUrl),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              minimumSize: const Size(0, 36),
            ),
            child: Text(l10n.privacyPolicy),
          ),
        ],
      ),
    );
  }
}

class _CodeStep extends ConsumerWidget {
  const _CodeStep({
    required this.email,
    required this.controller,
    required this.focusNode,
    required this.busy,
    required this.canVerify,
    required this.onChanged,
    required this.onVerify,
    required this.onChangeEmail,
    super.key,
  });

  final String email;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool busy;
  final bool canVerify;
  final VoidCallback onChanged;
  final VoidCallback onVerify;
  final VoidCallback onChangeEmail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final isMock = ref.watch(appConfigProvider).useMockApi;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xxl,
        AppSpacing.xl,
        AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.checkEmailTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: TaggitColors.ink,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.checkEmailBody(email),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              height: 1.4,
              color: TaggitColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          TextField(
            key: const Key('login.code'),
            controller: controller,
            focusNode: focusNode,
            enabled: !busy,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            onChanged: (_) => onChanged(),
            onSubmitted: (_) => onVerify(),
            style: const TextStyle(
              fontSize: 20,
              letterSpacing: 4,
              color: TaggitColors.ink,
            ),
            decoration: InputDecoration(
              hintText: l10n.codeHint,
              hintStyle: const TextStyle(
                fontSize: 18,
                letterSpacing: 0,
                color: TaggitColors.textSecondary,
              ),
              filled: false,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                borderSide: const BorderSide(color: Color(0xFF8E8E93)),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            key: const Key('login.verify'),
            label: l10n.verifyButton,
            height: 60,
            isLoading: busy,
            onPressed: canVerify ? onVerify : null,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            key: const Key('login.changeEmail'),
            onPressed: busy ? null : onChangeEmail,
            child: Text(l10n.changeEmail),
          ),
          if (isMock)
            Text(
              l10n.mockCodeHint,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: TaggitColors.textTertiary,
              ),
            ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: TaggitColors.redSoft,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: TaggitColors.red),
      ),
    );
  }
}
