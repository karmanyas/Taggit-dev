// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'TAGGIT';

  @override
  String get loginHeadline => 'Protect What Matters';

  @override
  String get loginSubheadline => 'Track what counts.';

  @override
  String get emailHint => 'Email address';

  @override
  String get continueButton => 'Continue';

  @override
  String get otpExplainer =>
      'We\'ll send a 6-digit verification code to confirm your email.';

  @override
  String get termsPrefix => 'By continuing, you agree to our';

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get checkEmailTitle => 'Check your email';

  @override
  String checkEmailBody(String email) {
    return 'We sent a 6-digit verification code to\n$email';
  }

  @override
  String get codeHint => '6-digit code';

  @override
  String get verifyButton => 'Verify';

  @override
  String get changeEmail => 'Change email address';

  @override
  String get mockCodeHint =>
      'Mock mode: any 6-digit code works (000000 is rejected).';

  @override
  String get sessionExpired =>
      'Your session has expired. Please sign in again.';

  @override
  String get errorInvalidCode =>
      'That code is incorrect. Check your email and try again.';

  @override
  String get errorCodeExpired => 'That code has expired. Request a new one.';

  @override
  String get errorTooManyAttempts => 'Too many attempts. Request a new code.';

  @override
  String get errorRateLimited => 'Please wait a minute before trying again.';

  @override
  String get linkOpenFailed => 'Couldn\'t open the link.';

  @override
  String get permissionsTitle => 'Permissions';

  @override
  String get permissionsBody =>
      'TAGGIT needs a few permissions to find, protect, and alert you about your devices.';

  @override
  String get permBluetoothTitle => 'Bluetooth';

  @override
  String get permBluetoothBody =>
      'Find and monitor your TAGGIT devices nearby.';

  @override
  String get permLocationTitle => 'Location';

  @override
  String get permLocationBody =>
      'Support Bluetooth scanning and last-known location features.';

  @override
  String get permCameraTitle => 'Camera';

  @override
  String get permCameraBody => 'Scan the QR code when adding a TAGGIT device.';

  @override
  String get permNotificationsTitle => 'Notifications';

  @override
  String get permNotificationsBody =>
      'Receive monitoring and out-of-range alerts.';

  @override
  String get allowPermissions => 'Allow permissions';

  @override
  String get myTaggits => 'My TAGGITs';

  @override
  String get myTaggitsEmptySubtitle => 'Your TAGGITs will appear here';

  @override
  String myTaggitsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count TAGGITs',
      one: '1 TAGGIT',
    );
    return '$_temp0 • Stay connected to what matters';
  }

  @override
  String get addFirstTaggitTitle => 'Add your first TAGGIT';

  @override
  String get addFirstTaggitBody =>
      'Scan your TAGGIT QR code to start monitoring your belongings.';

  @override
  String get addTaggit => 'Add TAGGIT';

  @override
  String get statusNearby => 'Nearby';

  @override
  String get statusNotDetected => 'Not detected';

  @override
  String lastSeen(String when) {
    return 'Last seen: $when';
  }

  @override
  String get justNow => 'Just now';

  @override
  String minutesAgo(int count) {
    return '$count min ago';
  }

  @override
  String hoursAgo(int count) {
    return '$count h ago';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get never => 'Never';

  @override
  String get rename => 'Rename';

  @override
  String get showLastLocation => 'Show last location';

  @override
  String get remove => 'Remove';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get close => 'Close';

  @override
  String get renameTaggitTitle => 'Rename TAGGIT';

  @override
  String get removeTaggitTitle => 'Remove TAGGIT?';

  @override
  String removeTaggitBody(String name) {
    return '$name will no longer be monitored.';
  }

  @override
  String get nameTaggitTitle => 'Name your TAGGIT';

  @override
  String get nameTaggitHint => 'What is it attached to?';

  @override
  String get nameTaggitPlaceholder => 'e.g. Backpack, Keys, Laptop bag';

  @override
  String get bleOff => 'Bluetooth is off. Turn it on to find your TAGGITs.';

  @override
  String get bleUnauthorized => 'Allow Bluetooth access to find your TAGGITs.';

  @override
  String get bleUnsupported => 'Bluetooth isn\'t available on this device.';

  @override
  String get locationOffForBle =>
      'Allow location. Android needs it to find your TAGGITs over Bluetooth.';

  @override
  String get locationApproximateForBle =>
      'Turn on Precise location. With approximate location, Android hides your TAGGITs from TAGGIT.';

  @override
  String get allow => 'Allow';

  @override
  String get turnOn => 'Turn on';

  @override
  String get openSettings => 'Open settings';

  @override
  String get scanTitle => 'Add TAGGIT';

  @override
  String get scanHint => 'Point your camera at the QR code on your TAGGIT.';

  @override
  String get torch => 'Flashlight';

  @override
  String get enterCodeManually => 'Enter code manually';

  @override
  String get manualCodeHint => 'e.g. DC:0D:30:32:71:50';

  @override
  String get notATaggitCode =>
      'That code isn\'t a TAGGIT. Try the QR code on your device.';

  @override
  String taggitAdded(String name) {
    return '$name added';
  }

  @override
  String get taggitAlreadyAdded => 'This TAGGIT is already in your list.';

  @override
  String get taggitOwnedByAnotherAccount =>
      'This TAGGIT is registered to another account.';

  @override
  String get connectTaggitTitle => 'Connecting to your TAGGIT';

  @override
  String get yourTaggit => 'your TAGGIT';

  @override
  String tagSearching(String name) {
    return 'Looking for $name. Keep it close to your phone.';
  }

  @override
  String get tagReading => 'Found it. Connecting…';

  @override
  String get tagConnected => 'Connected';

  @override
  String get tagFoundNoDetails =>
      'Found it nearby, but couldn\'t connect to read its details.';

  @override
  String get tagNotFound =>
      'Couldn\'t find this TAGGIT. Make sure it\'s switched on and close to your phone.';

  @override
  String get tagBluetoothOff =>
      'Bluetooth is off or not allowed. Turn it on to connect to your TAGGIT.';

  @override
  String get addAnyway => 'Add anyway';

  @override
  String get tryAgain => 'Try again';

  @override
  String get deviceInfo => 'Device info';

  @override
  String get batteryLabel => 'Battery';

  @override
  String batteryValue(int percent) {
    return '$percent%';
  }

  @override
  String get modelLabel => 'Model';

  @override
  String get makerLabel => 'Maker';

  @override
  String get firmwareLabel => 'Firmware';

  @override
  String get checkedLabel => 'Checked';

  @override
  String get calibrateDistance => 'Calibrate distance';

  @override
  String calibrateIntro(String name) {
    return 'Put $name exactly 1 metre from your phone, about an arm\'s length, with nothing in between. Keep both still while it measures for 15 seconds.';
  }

  @override
  String calibrateCurrent(int rssi) {
    return 'Calibrated on this phone: $rssi dBm at 1 m.';
  }

  @override
  String get calibrateStart => 'Start';

  @override
  String calibrateMeasuring(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Measuring… $count readings',
      one: 'Measuring… 1 reading',
      zero: 'Measuring… waiting for the signal',
    );
    return '$_temp0';
  }

  @override
  String calibrateDone(String name, int rssi) {
    return 'Done. Distances to $name now use this phone\'s measurement: $rssi dBm at 1 m.';
  }

  @override
  String calibrateFailed(String name) {
    return 'Couldn\'t hear $name often enough. Check it\'s switched on and 1 m away, then try again.';
  }

  @override
  String get calibrateReset => 'Use the default';

  @override
  String get done => 'Done';

  @override
  String get cameraDenied =>
      'Camera access is needed to scan your TAGGIT\'s QR code.';

  @override
  String get cameraUnavailable => 'The camera couldn\'t be started.';

  @override
  String get settingsTitle => 'Account';

  @override
  String get signedIn => 'Signed in';

  @override
  String get appPermissions => 'App permissions';

  @override
  String environmentLabel(String name) {
    return 'Environment: $name';
  }

  @override
  String get outOfRangeAlerts => 'Out-of-range alerts';

  @override
  String get outOfRangeAlertsOn =>
      'Get notified when a TAGGIT is left behind, even with the app closed.';

  @override
  String get outOfRangeAlertsOff =>
      'Off. You won\'t be told if a TAGGIT is left behind.';

  @override
  String get outOfRangeAlertsNeedsPermission =>
      'Needs precise Location, Nearby devices and Notifications. Allow them in App permissions.';

  @override
  String get outOfRangeAlertsUnsupported => 'Not available on this phone yet.';

  @override
  String get monitorChannelName => 'Monitoring';

  @override
  String monitorNotificationTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Watching $count TAGGITs',
      one: 'Watching 1 TAGGIT',
    );
    return '$_temp0';
  }

  @override
  String get monitorNotificationBody =>
      'You\'ll get an alert if one is left behind.';

  @override
  String get monitorBluetoothOff =>
      'Bluetooth is off. Turn it on to keep watching your TAGGITs.';

  @override
  String get monitorPausedTitle => 'Out-of-range alerts are paused';

  @override
  String get monitorPausedBody => 'Open TAGGIT to turn them back on.';

  @override
  String outOfRangeAlertTitle(String name) {
    return '$name is out of range';
  }

  @override
  String get outOfRangeAlertBody =>
      'Your phone can\'t hear it any more. Make sure you haven\'t left it behind.';

  @override
  String get mockApiLabel => 'Mock API';

  @override
  String get simulatedBleLabel => 'Simulated Bluetooth';

  @override
  String get signOut => 'Sign out';

  @override
  String get retry => 'Retry';

  @override
  String get genericError => 'Something went wrong. Please try again.';
}
