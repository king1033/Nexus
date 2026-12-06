/// BaoCode's public mobile download URLs, used by Settings → Mobile and
/// the legacy website QR assets.
/// The Worker resolves these links to the current BaoCode releases.
library;

/// The site they are on.
const phoneDownloadSite = 'https://baocode.dev';

/// BaoCode's own site, the third-party guide wherever Nexus has no feature.
const baocodeSite = '$phoneDownloadSite/';

/// Each phone's link on [phoneDownloadSite], by the download page's card:
/// Android's APK, iOS's TestFlight beta.
const phoneDownloadTargets = {'android': '/dl/android', 'ios': '/dl/ios'};

/// [os]'s download, in full.
String phoneDownloadUrl(String os) =>
    '$phoneDownloadSite${phoneDownloadTargets[os]}';
