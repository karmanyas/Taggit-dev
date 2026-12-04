import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/theme/app_tokens.dart';
import 'package:taggit/core/widgets/taggit_logo.dart';

/// Shown while the session is being restored. The router moves away from it
/// automatically once auth state resolves.
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: TaggitColors.surface,
        body: Center(child: TaggitLogo(height: 48)),
      ),
    );
  }
}
