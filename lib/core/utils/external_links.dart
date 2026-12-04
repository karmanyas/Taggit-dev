import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/extensions/context_extensions.dart';
import 'package:taggit/core/logging/app_logger.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens [url] in the external browser / handling app (e.g. Google Maps).
/// Shows a snackbar if nothing can handle it.
Future<void> openExternalLink(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final failedText = context.l10n.linkOpenFailed;
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } on Object catch (e) {
    AppLogger.warning('Could not open $url', tag: 'links', error: e);
  }
  if (!opened) {
    messenger?.showSnackBar(SnackBar(content: Text(failedText)));
  }
}

/// Google Maps link for a coordinate. Opens the Maps app when installed.
String googleMapsUrl(double latitude, double longitude) =>
    'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
