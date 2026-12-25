/// Where the app's own pages are on the web, and how to reach its maker. The website (tools/site/build.cjs
/// reads these lines) and the Google Play listing use the same addresses.
library;

/// The app's website, published from the gh-pages branch.
const siteUrl = 'https://yassine1158.github.io/nafas-android/';

/// The privacy policy on the website (the address Google Play asks for).
const privacyUrl = '${siteUrl}privacy.html';

/// Where a community account is deleted without the app.
const deleteUrl = '${siteUrl}delete.html';

/// Nafas on Google Play, where it is sold (the website links it once the listing is up).
const playUrl = 'https://play.google.com/store/apps/details?id=com.nafas.app';

/// The email address people write to about their data, also the Google Play listing's contact; left empty, they
/// would write on [issuesUrl].
const contactEmail = 'yassinechaabane72@gmail.com';

/// The project's questions page.
const issuesUrl = 'https://github.com/yassine1158/nafas-android/issues';

/// How the privacy policy says to reach us: [contactEmail], or else [issuesUrl].
const privacyContact = contactEmail == '' ? issuesUrl : contactEmail;

/// When the privacy policy last changed (an ISO date): its "Last updated" line.
const privacyDate = '2026-12-24';
