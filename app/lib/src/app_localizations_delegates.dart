import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart' as sdk;

import 'package:compendium_app/l10n/app_localizations.dart';

/// The app's localization delegates: the generated ones, which bring
/// material_ui's and cupertino_ui's, plus the SDK's own Material and Cupertino
/// delegates.
///
/// The SDK pair is for widgets still built on Flutter's own Material library:
/// the User Guide's flutter_markdown_plus text (#2702). Its selection toolbar
/// is built in the app's root overlay, outside the subtree the guide bridges,
/// and labels its buttons from the SDK MaterialLocalizations (and, on iOS and
/// macOS, the SDK CupertinoLocalizations); without them at the root, opening
/// it throws. Remove the pair with the guide's bridge, once
/// flutter_markdown_plus moves to material_ui.
const List<LocalizationsDelegate<dynamic>> appLocalizationsDelegates = [
  ...AppLocalizations.localizationsDelegates,
  // Deprecated only as a temporary migration aid, like the guide's bridge.
  // ignore: deprecated_member_use
  sdk.GlobalMaterialLocalizations.delegate,
  // ignore: deprecated_member_use
  sdk.GlobalCupertinoLocalizations.delegate,
];
