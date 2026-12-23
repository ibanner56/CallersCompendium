/// Static app identity used by the About/Licenses section (settings) and any
/// other in-app attribution surface. Screens that show the version to the user
/// use [kUpdaterVersion], which carries any beta suffix.
///
/// The version is kept as a plain constant rather than read at runtime via a
/// plugin (e.g. `package_info_plus`): the app has no existing runtime version
/// mechanism, and pulling in a platform plugin purely to echo the pubspec
/// version would add build/test surface for no functional gain. This constant
/// is the single in-code source of truth and **must be kept in step with the
/// `version:` field in `app/pubspec.yaml`** (exactly `X.Y.Z`, with no suffix).
library;

/// Human-facing application name.
const String kAppName = "Caller's Compendium";

/// Marketing version, always bare (no beta suffix). Mirror the exact `version:` in `app/pubspec.yaml`.
const String kAppVersion = '1.0.0';

/// Human-facing release codename.
///
/// Release builds inject the resolved annotated-tag codename through
/// `CALLERS_COMPENDIUM_RELEASE_CODENAME`; local and development builds use the
/// current release codename as a fallback.
const String kAppCodename = String.fromEnvironment(
  'CALLERS_COMPENDIUM_RELEASE_CODENAME',
  defaultValue: 'Hands Four',
);

/// Release identity the strict updater compares with manifest versions.
///
/// Release builds inject the tag-derived SemVer through
/// `CALLERS_COMPENDIUM_RELEASE_VERSION`, so a beta build identifies itself as
/// `X.Y.Z-beta` while the marketing version remains the bare `X.Y.Z` required
/// by `app/pubspec.yaml`. Development and non-release builds use [kAppVersion].
const String kUpdaterVersion = String.fromEnvironment(
  'CALLERS_COMPENDIUM_RELEASE_VERSION',
  defaultValue: kAppVersion,
);

/// The project's canonical source repository. Surfaced in the About section to
/// satisfy the AGPL-3.0-only obligation to offer the corresponding source, and used
/// as the "View source" link target.
const String kSourceRepoUrl = 'https://github.com/ibanner56/CallersCompendium';

/// The repository's Bug report form (`.github/ISSUE_TEMPLATE/bug_report.yml`),
/// where the startup error screens send someone reporting a problem first.
const String kBugReportFormUrl =
    '$kSourceRepoUrl/issues/new?template=bug_report.yml';

/// The repository's General feedback form
/// (`.github/ISSUE_TEMPLATE/general_feedback.yml`) with its title and first answer
/// started, where
/// Settings ▸ General ▸ Language sends someone correcting a translation.
const String kTranslationFeedbackFormUrl =
    '$kSourceRepoUrl/issues/new?template=general_feedback.yml'
    '&title=%5BTranslation%5D%3A%20'
    '&goal=Correct%20a%20translation.%20Language%3A%20';

/// The project's email address, as the README lists it. The startup error
/// screens offer it after the Bug report form, and Settings offers it after
/// Correct a translation, for someone without GitHub.
const String kProjectEmail = 'compendium@contra.dance';

/// SPDX identifier for the application's own license. The repository is
/// licensed under the GNU Affero General Public License, version 3 (see the
/// top-level `LICENSE` file and the README license badge). The `LICENSE` text
/// is plain AGPLv3 with no "or (at your option) any later version" grant, so
/// the exact SPDX id is `AGPL-3.0-only`.
const String kAppLicenseSpdx = 'AGPL-3.0-only';
