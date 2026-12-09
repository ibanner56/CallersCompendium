import '../../l10n/app_localizations.dart';

/// [license] as a person reads it. The SPDX keyword `NONE` (no licence is
/// granted) reads as a localized "No license" rather than a bare "NONE",
/// which can be taken for "no restrictions"; any other value is shown as
/// recorded.
String licenseLabel(AppLocalizations l10n, String license) =>
    license.trim().toUpperCase() == 'NONE' ? l10n.licenseNone : license;
