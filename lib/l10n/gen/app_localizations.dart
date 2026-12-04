import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'TAGGIT'**
  String get appTitle;

  /// No description provided for @loginHeadline.
  ///
  /// In en, this message translates to:
  /// **'Protect What Matters'**
  String get loginHeadline;

  /// No description provided for @loginSubheadline.
  ///
  /// In en, this message translates to:
  /// **'Track what counts.'**
  String get loginSubheadline;

  /// No description provided for @emailHint.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get emailHint;

  /// No description provided for @continueButton.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueButton;

  /// No description provided for @otpExplainer.
  ///
  /// In en, this message translates to:
  /// **'We\'ll send a 6-digit verification code to confirm your email.'**
  String get otpExplainer;

  /// No description provided for @termsPrefix.
  ///
  /// In en, this message translates to:
  /// **'By continuing, you agree to our'**
  String get termsPrefix;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// No description provided for @checkEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Check your email'**
  String get checkEmailTitle;

  /// No description provided for @checkEmailBody.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit verification code to\n{email}'**
  String checkEmailBody(String email);

  /// No description provided for @codeHint.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get codeHint;

  /// No description provided for @verifyButton.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get verifyButton;

  /// No description provided for @changeEmail.
  ///
  /// In en, this message translates to:
  /// **'Change email address'**
  String get changeEmail;

  /// No description provided for @mockCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Mock mode: any 6-digit code works (000000 is rejected).'**
  String get mockCodeHint;

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please sign in again.'**
  String get sessionExpired;

  /// No description provided for @errorInvalidCode.
  ///
  /// In en, this message translates to:
  /// **'That code is incorrect. Check your email and try again.'**
  String get errorInvalidCode;

  /// No description provided for @errorCodeExpired.
  ///
  /// In en, this message translates to:
  /// **'That code has expired. Request a new one.'**
  String get errorCodeExpired;

  /// No description provided for @errorTooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Request a new code.'**
  String get errorTooManyAttempts;

  /// No description provided for @errorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Please wait a minute before trying again.'**
  String get errorRateLimited;

  /// No description provided for @linkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the link.'**
  String get linkOpenFailed;

  /// No description provided for @permissionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get permissionsTitle;

  /// No description provided for @permissionsBody.
  ///
  /// In en, this message translates to:
  /// **'TAGGIT needs a few permissions to find, protect, and alert you about your devices.'**
  String get permissionsBody;

  /// No description provided for @permBluetoothTitle.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth'**
  String get permBluetoothTitle;

  /// No description provided for @permBluetoothBody.
  ///
  /// In en, this message translates to:
  /// **'Find and monitor your TAGGIT devices nearby.'**
  String get permBluetoothBody;

  /// No description provided for @permLocationTitle.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get permLocationTitle;

  /// No description provided for @permLocationBody.
  ///
  /// In en, this message translates to:
  /// **'Support Bluetooth scanning and last-known location features.'**
  String get permLocationBody;

  /// No description provided for @permCameraTitle.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get permCameraTitle;

  /// No description provided for @permCameraBody.
  ///
  /// In en, this message translates to:
  /// **'Scan the QR code when adding a TAGGIT device.'**
  String get permCameraBody;

  /// No description provided for @permNotificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get permNotificationsTitle;

  /// No description provided for @permNotificationsBody.
  ///
  /// In en, this message translates to:
  /// **'Receive monitoring and out-of-range alerts.'**
  String get permNotificationsBody;

  /// No description provided for @allowPermissions.
  ///
  /// In en, this message translates to:
  /// **'Allow permissions'**
  String get allowPermissions;

  /// No description provided for @myTaggits.
  ///
  /// In en, this message translates to:
  /// **'My TAGGITs'**
  String get myTaggits;

  /// No description provided for @myTaggitsEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your TAGGITs will appear here'**
  String get myTaggitsEmptySubtitle;

  /// No description provided for @myTaggitsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 TAGGIT} other{{count} TAGGITs}} • Stay connected to what matters'**
  String myTaggitsCount(int count);

  /// No description provided for @addFirstTaggitTitle.
  ///
  /// In en, this message translates to:
  /// **'Add your first TAGGIT'**
  String get addFirstTaggitTitle;

  /// No description provided for @addFirstTaggitBody.
  ///
  /// In en, this message translates to:
  /// **'Scan your TAGGIT QR code to start monitoring your belongings.'**
  String get addFirstTaggitBody;

  /// No description provided for @addTaggit.
  ///
  /// In en, this message translates to:
  /// **'Add TAGGIT'**
  String get addTaggit;

  /// No description provided for @statusNearby.
  ///
  /// In en, this message translates to:
  /// **'Nearby'**
  String get statusNearby;

  /// No description provided for @statusNotDetected.
  ///
  /// In en, this message translates to:
  /// **'Not detected'**
  String get statusNotDetected;

  /// No description provided for @lastSeen.
  ///
  /// In en, this message translates to:
  /// **'Last seen: {when}'**
  String lastSeen(String when);

  /// No description provided for @justNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get justNow;

  /// No description provided for @minutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} min ago'**
  String minutesAgo(int count);

  /// No description provided for @hoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} h ago'**
  String hoursAgo(int count);

  /// No description provided for @daysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day ago} other{{count} days ago}}'**
  String daysAgo(int count);

  /// No description provided for @never.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get never;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @showLastLocation.
  ///
  /// In en, this message translates to:
  /// **'Show last location'**
  String get showLastLocation;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @renameTaggitTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename TAGGIT'**
  String get renameTaggitTitle;

  /// No description provided for @removeTaggitTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove TAGGIT?'**
  String get removeTaggitTitle;

  /// No description provided for @removeTaggitBody.
  ///
  /// In en, this message translates to:
  /// **'{name} will no longer be monitored.'**
  String removeTaggitBody(String name);

  /// No description provided for @nameTaggitTitle.
  ///
  /// In en, this message translates to:
  /// **'Name your TAGGIT'**
  String get nameTaggitTitle;

  /// No description provided for @nameTaggitHint.
  ///
  /// In en, this message translates to:
  /// **'What is it attached to?'**
  String get nameTaggitHint;

  /// No description provided for @nameTaggitPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'e.g. Backpack, Keys, Laptop bag'**
  String get nameTaggitPlaceholder;

  /// No description provided for @bleOff.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is off. Turn it on to find your TAGGITs.'**
  String get bleOff;

  /// No description provided for @bleUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'Allow Bluetooth access to find your TAGGITs.'**
  String get bleUnauthorized;

  /// No description provided for @bleUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth isn\'t available on this device.'**
  String get bleUnsupported;

  /// No description provided for @locationOffForBle.
  ///
  /// In en, this message translates to:
  /// **'Allow location. Android needs it to find your TAGGITs over Bluetooth.'**
  String get locationOffForBle;

  /// No description provided for @locationApproximateForBle.
  ///
  /// In en, this message translates to:
  /// **'Turn on Precise location. With approximate location, Android hides your TAGGITs from TAGGIT.'**
  String get locationApproximateForBle;

  /// No description provided for @allow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get allow;

  /// No description provided for @turnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get turnOn;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @scanTitle.
  ///
  /// In en, this message translates to:
  /// **'Add TAGGIT'**
  String get scanTitle;

  /// No description provided for @scanHint.
  ///
  /// In en, this message translates to:
  /// **'Point your camera at the QR code on your TAGGIT.'**
  String get scanHint;

  /// No description provided for @torch.
  ///
  /// In en, this message translates to:
  /// **'Flashlight'**
  String get torch;

  /// No description provided for @enterCodeManually.
  ///
  /// In en, this message translates to:
  /// **'Enter code manually'**
  String get enterCodeManually;

  /// No description provided for @manualCodeHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. DC:0D:30:32:71:50'**
  String get manualCodeHint;

  /// No description provided for @notATaggitCode.
  ///
  /// In en, this message translates to:
  /// **'That code isn\'t a TAGGIT. Try the QR code on your device.'**
  String get notATaggitCode;

  /// No description provided for @taggitAdded.
  ///
  /// In en, this message translates to:
  /// **'{name} added'**
  String taggitAdded(String name);

  /// No description provided for @taggitAlreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'This TAGGIT is already in your list.'**
  String get taggitAlreadyAdded;

  /// No description provided for @taggitOwnedByAnotherAccount.
  ///
  /// In en, this message translates to:
  /// **'This TAGGIT is registered to another account.'**
  String get taggitOwnedByAnotherAccount;

  /// No description provided for @connectTaggitTitle.
  ///
  /// In en, this message translates to:
  /// **'Connecting to your TAGGIT'**
  String get connectTaggitTitle;

  /// No description provided for @yourTaggit.
  ///
  /// In en, this message translates to:
  /// **'your TAGGIT'**
  String get yourTaggit;

  /// No description provided for @tagSearching.
  ///
  /// In en, this message translates to:
  /// **'Looking for {name}. Keep it close to your phone.'**
  String tagSearching(String name);

  /// No description provided for @tagReading.
  ///
  /// In en, this message translates to:
  /// **'Found it. Connecting…'**
  String get tagReading;

  /// No description provided for @tagConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get tagConnected;

  /// No description provided for @tagFoundNoDetails.
  ///
  /// In en, this message translates to:
  /// **'Found it nearby, but couldn\'t connect to read its details.'**
  String get tagFoundNoDetails;

  /// No description provided for @tagNotFound.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t find this TAGGIT. Make sure it\'s switched on and close to your phone.'**
  String get tagNotFound;

  /// No description provided for @tagBluetoothOff.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is off or not allowed. Turn it on to connect to your TAGGIT.'**
  String get tagBluetoothOff;

  /// No description provided for @addAnyway.
  ///
  /// In en, this message translates to:
  /// **'Add anyway'**
  String get addAnyway;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @deviceInfo.
  ///
  /// In en, this message translates to:
  /// **'Device info'**
  String get deviceInfo;

  /// No description provided for @batteryLabel.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get batteryLabel;

  /// No description provided for @batteryValue.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String batteryValue(int percent);

  /// No description provided for @modelLabel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get modelLabel;

  /// No description provided for @makerLabel.
  ///
  /// In en, this message translates to:
  /// **'Maker'**
  String get makerLabel;

  /// No description provided for @firmwareLabel.
  ///
  /// In en, this message translates to:
  /// **'Firmware'**
  String get firmwareLabel;

  /// No description provided for @checkedLabel.
  ///
  /// In en, this message translates to:
  /// **'Checked'**
  String get checkedLabel;

  /// No description provided for @calibrateDistance.
  ///
  /// In en, this message translates to:
  /// **'Calibrate distance'**
  String get calibrateDistance;

  /// No description provided for @calibrateIntro.
  ///
  /// In en, this message translates to:
  /// **'Put {name} exactly 1 metre from your phone, about an arm\'s length, with nothing in between. Keep both still while it measures for 15 seconds.'**
  String calibrateIntro(String name);

  /// No description provided for @calibrateCurrent.
  ///
  /// In en, this message translates to:
  /// **'Calibrated on this phone: {rssi} dBm at 1 m.'**
  String calibrateCurrent(int rssi);

  /// No description provided for @calibrateStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get calibrateStart;

  /// No description provided for @calibrateMeasuring.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Measuring… waiting for the signal} =1{Measuring… 1 reading} other{Measuring… {count} readings}}'**
  String calibrateMeasuring(int count);

  /// No description provided for @calibrateDone.
  ///
  /// In en, this message translates to:
  /// **'Done. Distances to {name} now use this phone\'s measurement: {rssi} dBm at 1 m.'**
  String calibrateDone(String name, int rssi);

  /// No description provided for @calibrateFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t hear {name} often enough. Check it\'s switched on and 1 m away, then try again.'**
  String calibrateFailed(String name);

  /// No description provided for @calibrateReset.
  ///
  /// In en, this message translates to:
  /// **'Use the default'**
  String get calibrateReset;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @cameraDenied.
  ///
  /// In en, this message translates to:
  /// **'Camera access is needed to scan your TAGGIT\'s QR code.'**
  String get cameraDenied;

  /// No description provided for @cameraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The camera couldn\'t be started.'**
  String get cameraUnavailable;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsTitle;

  /// No description provided for @signedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get signedIn;

  /// No description provided for @appPermissions.
  ///
  /// In en, this message translates to:
  /// **'App permissions'**
  String get appPermissions;

  /// No description provided for @environmentLabel.
  ///
  /// In en, this message translates to:
  /// **'Environment: {name}'**
  String environmentLabel(String name);

  /// No description provided for @outOfRangeAlerts.
  ///
  /// In en, this message translates to:
  /// **'Out-of-range alerts'**
  String get outOfRangeAlerts;

  /// No description provided for @outOfRangeAlertsOn.
  ///
  /// In en, this message translates to:
  /// **'Get notified when a TAGGIT is left behind, even with the app closed.'**
  String get outOfRangeAlertsOn;

  /// No description provided for @outOfRangeAlertsOff.
  ///
  /// In en, this message translates to:
  /// **'Off. You won\'t be told if a TAGGIT is left behind.'**
  String get outOfRangeAlertsOff;

  /// No description provided for @outOfRangeAlertsNeedsPermission.
  ///
  /// In en, this message translates to:
  /// **'Needs precise Location, Nearby devices and Notifications. Allow them in App permissions.'**
  String get outOfRangeAlertsNeedsPermission;

  /// No description provided for @outOfRangeAlertsUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Not available on this phone yet.'**
  String get outOfRangeAlertsUnsupported;

  /// No description provided for @monitorChannelName.
  ///
  /// In en, this message translates to:
  /// **'Monitoring'**
  String get monitorChannelName;

  /// No description provided for @monitorNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Watching 1 TAGGIT} other{Watching {count} TAGGITs}}'**
  String monitorNotificationTitle(int count);

  /// No description provided for @monitorNotificationBody.
  ///
  /// In en, this message translates to:
  /// **'You\'ll get an alert if one is left behind.'**
  String get monitorNotificationBody;

  /// No description provided for @monitorBluetoothOff.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is off. Turn it on to keep watching your TAGGITs.'**
  String get monitorBluetoothOff;

  /// No description provided for @monitorPausedTitle.
  ///
  /// In en, this message translates to:
  /// **'Out-of-range alerts are paused'**
  String get monitorPausedTitle;

  /// No description provided for @monitorPausedBody.
  ///
  /// In en, this message translates to:
  /// **'Open TAGGIT to turn them back on.'**
  String get monitorPausedBody;

  /// No description provided for @outOfRangeAlertTitle.
  ///
  /// In en, this message translates to:
  /// **'{name} is out of range'**
  String outOfRangeAlertTitle(String name);

  /// No description provided for @outOfRangeAlertBody.
  ///
  /// In en, this message translates to:
  /// **'Your phone can\'t hear it any more. Make sure you haven\'t left it behind.'**
  String get outOfRangeAlertBody;

  /// No description provided for @mockApiLabel.
  ///
  /// In en, this message translates to:
  /// **'Mock API'**
  String get mockApiLabel;

  /// No description provided for @simulatedBleLabel.
  ///
  /// In en, this message translates to:
  /// **'Simulated Bluetooth'**
  String get simulatedBleLabel;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @genericError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get genericError;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
