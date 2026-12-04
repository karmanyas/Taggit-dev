import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/app/router/app_router.dart';
import 'package:taggit/core/di/core_providers.dart';
import 'package:taggit/core/extensions/context_extensions.dart';
import 'package:taggit/core/theme/app_theme.dart';
import 'package:taggit/features/alerts/presentation/controllers/out_of_range_alerts_controller.dart';
import 'package:taggit/l10n/gen/app_localizations.dart';

class TaggitApp extends ConsumerWidget {
  const TaggitApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final config = ref.watch(appConfigProvider);
    // Keeps the background monitor in step on every screen.
    ref.listen(outOfRangeAlertsProvider, (_, _) {});

    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      // The TAGGIT design is light-only.
      theme: AppTheme.light(),
      themeMode: ThemeMode.light,
      routerConfig: router,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      // Corner ribbon on non-prod builds so testers always know which
      // environment they are looking at.
      builder: (context, child) => config.isProd
          ? child!
          : Banner(
              message: config.environment.name.toUpperCase(),
              location: BannerLocation.topEnd,
              child: child!,
            ),
    );
  }
}
