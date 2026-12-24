/// The pages and how you move between them, as in the web app (js/app/router.js, js/app/nav.js).
///
/// Each page has the tab that lights up for it and, for a sub-page, the page its arrow returns to.
/// The app keeps its own list of visited pages, so tabs don't pile up: a sub-page returns to where
/// you came from, a tab returns to Today, and Today leaves the app. Each page is where you left it
/// when you go back to it, or come back to its tab; a page opened anew starts at the top.
library;

import 'package:material_ui/material_ui.dart';

import 'community/activity.dart';
import 'community/create.dart';
import 'community/doctors.dart';
import 'community/explore.dart';
import 'community/feed.dart';
import 'community/messages.dart';
import 'community/profile.dart';
import 'health.dart';
import 'me.dart';
import 'photos.dart';
import 'privacy.dart';
import 'money.dart';
import 'move.dart';
import 'progress.dart';
import 'scope.dart';
import 'sub_page.dart';
import 'today.dart';

class PageInfo {
  const PageInfo({required this.tab, this.parent, required this.title, this.bar = false, this.anyTab = false});

  /// The tab that lights up in the bottom bar.
  final String tab;

  /// The page the arrow returns to; a page with one is a sub-page.
  final String? parent;

  /// The translation key of the page's name.
  final String title;

  /// The community bar on top in place of the header (the community's own pages).
  final bool bar;

  /// Opened from more than one tab (the privacy policy: from Me and from the community's join card): the
  /// tab it was opened from stays lit, and Back returns there.
  final bool anyTab;
}

/// The bottom bar, in order.
const tabs = ['home', 'health', 'community', 'move', 'me'];

/// Every page, by the web app's names.
const pages = <String, PageInfo>{
  'home': PageInfo(tab: 'home', title: 'nav.home'),
  'money': PageInfo(tab: 'home', parent: 'home', title: 'pg.money'),
  'health': PageInfo(tab: 'health', title: 'nav.health'),
  'symptoms': PageInfo(tab: 'health', parent: 'health', title: 'sym.title'),
  'community': PageInfo(tab: 'community', title: 'nav.community', bar: true),
  'move': PageInfo(tab: 'move', title: 'nav.move'),
  'games': PageInfo(tab: 'move', parent: 'move', title: 'move.games'),
  'me': PageInfo(tab: 'me', title: 'nav.me'),
  'progress': PageInfo(tab: 'me', parent: 'me', title: 'prog.title'),
  'badges': PageInfo(tab: 'me', parent: 'me', title: 'prog.badges'),
  'triggers': PageInfo(tab: 'me', parent: 'me', title: 'prog.triggers'),
  'journal': PageInfo(tab: 'me', parent: 'me', title: 'prog.journal'),
  'photos': PageInfo(tab: 'me', parent: 'me', title: 'photo.section'),
  'prefs': PageInfo(tab: 'me', parent: 'me', title: 'me.settings'),
  'reasons': PageInfo(tab: 'me', parent: 'me', title: 'pf.reasons'),
  // The community's (js/community): its own pages under its bar, and sub-pages. A person's profile and a chat
  // show the person's name.
  'post': PageInfo(tab: 'community', parent: 'community', title: 'c.postT'),
  'explore': PageInfo(tab: 'community', title: 'c.explore', bar: true),
  'create': PageInfo(tab: 'community', title: 'c.newPost', bar: true),
  'activity': PageInfo(tab: 'community', title: 'c.activity', bar: true),
  'inbox': PageInfo(tab: 'community', title: 'c.messages', bar: true),
  'chat': PageInfo(tab: 'community', parent: 'inbox', title: 'c.messages'),
  'user': PageInfo(tab: 'community', title: 'c.myProfile', bar: true),
  'person': PageInfo(tab: 'community', parent: 'community', title: 'c.viewProfile'),
  'doctors': PageInfo(tab: 'me', parent: 'me', title: 'dr.ask'),
  'mod': PageInfo(tab: 'me', parent: 'me', title: 'mod.title'),
  'privacy': PageInfo(tab: 'me', parent: 'me', title: 'priv.title', anyTab: true),
};

/// Opens [uid]'s profile: mine is one of the community's own pages, another's a sub-page (profile.js).
void openUser(BuildContext context, String uid) {
  final s = NafasScope.read(context);
  s.community.setView(user: uid);
  s.nav.go(uid == s.community.me ? 'user' : 'person');
}

/// Opens the post [key] (`<uid>:<id>`) on its own page.
void openPost(BuildContext context, String key) {
  final s = NafasScope.read(context);
  s.community.setView(post: key);
  s.nav.go('post');
}

/// Opens the messages with [uid].
void openChat(BuildContext context, String uid) {
  final s = NafasScope.read(context);
  s.community.setView(chat: uid);
  s.nav.go('chat');
}

/// The visited pages (nav.js's navS): [stack] starts with Today and ends with the page on screen.
class NavModel extends ChangeNotifier {
  List<String> _stack = ['home'];
  final _y = <String, double>{};
  final _scrolls = <String, ScrollController>{};

  List<String> get stack => List.unmodifiable(_stack);

  /// The page on screen.
  String get current => _stack.last;

  /// On Today, with nowhere further back to go: Back leaves the app.
  bool get atToday => _stack.length == 1;

  /// The tab lit in the bottom bar: the page on screen's, or for a page opened from any tab, the tab of the
  /// page it was opened from.
  String get tab => pages[_stack.lastWhere((k) => !pages[k]!.anyTab, orElse: () => 'home')]!.tab;

  /// Opens page [v]. A page without a parent comes after Today, and after its tab when that is another
  /// one (navRoot: your profile sits on the community tab); a page already in the list is gone back to;
  /// any other page goes on top, at its top.
  void go(String v) {
    final info = pages[v];
    if (info == null) throw ArgumentError.value(v, 'v', 'no such page');
    if (v == current) return;
    _keepScroll(current);
    if (info.parent == null) {
      final tab = info.tab;
      _stack = v == 'home' ? ['home'] : ['home', if (tab != v && tab != 'home' && pages[tab]?.parent == null) tab, v];
    } else if (_stack.contains(v)) {
      _stack = _stack.sublist(0, _stack.indexOf(v) + 1);
    } else {
      _stack = [..._stack, v];
      _y.remove(v);
    }
    notifyListeners();
  }

  /// Goes to the page before this one. False on Today.
  bool back() {
    if (atToday) return false;
    go(_stack[_stack.length - 2]);
    return true;
  }

  /// Something on the page to bring into view once it shows: 'pledge' (today's promise, from the icon's
  /// shortcut or a reminder). The page clears it.
  final reveal = ValueNotifier<String?>(null);

  @override
  void dispose() {
    reveal.dispose();
    super.dispose();
  }

  /// Back to Today, forgetting where pages were (on entering the app).
  void reset() {
    _stack = ['home'];
    _y.clear();
    notifyListeners();
  }

  /// Where page [k] starts when it is built: where it was left, or the top.
  double offsetOf(String k) => _y[k] ?? 0;

  /// Page [k] shows with [c]; while it does, leaving the page remembers where it was.
  void attach(String k, ScrollController c) => _scrolls[k] = c;

  void detach(String k, ScrollController c) {
    if (_scrolls[k] == c) _scrolls.remove(k);
  }

  void _keepScroll(String k) {
    final c = _scrolls[k];
    if (c != null && c.hasClients) _y[k] = c.offset;
  }

  /// Brings the page on screen back to its top (tapping the tab you are on).
  void toTop({required bool animate}) {
    final c = _scrolls[current];
    if (c == null || !c.hasClients) return;
    if (animate) {
      c.animateTo(0, duration: const Duration(milliseconds: 360), curve: Curves.easeInOutCubic);
    } else {
      c.jumpTo(0);
    }
  }
}

/// The page [id]. Pages not ported yet show their name.
Widget buildPage(String id) => switch (id) {
      'home' => const TodayPage(),
      'money' => const MoneyPage(),
      'health' => const HealthPage(),
      'symptoms' => const SymptomsPage(),
      'progress' => const ProgressPage(),
      'badges' => const BadgesPage(),
      'triggers' => const TriggersPage(),
      'journal' => const JournalPage(),
      'me' => const MePage(),
      'prefs' => const PrefsPage(),
      'reasons' => const ReasonsPage(),
      'photos' => const PhotosPage(),
      'move' => const MovePage(),
      'games' => const GamesPage(),
      'community' => const FeedPage(),
      'post' => const PostPage(),
      'create' => const CreatePage(),
      'explore' => const ExplorePage(),
      'activity' => const ActivityPage(),
      'user' => const UserPage(mine: true),
      'person' => const UserPage(mine: false),
      'inbox' => const InboxPage(),
      'chat' => const ChatPage(),
      'doctors' => const DoctorsPage(),
      'mod' => const ModPage(),
      'privacy' => const PrivacyPage(),
      _ => PlaceholderPage(id: id),
    };

/// A page still to come: its name and nothing else.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final info = pages[id]!;
    return NafasPage(id: id, hero: info.parent == null && !info.bar ? BandHero(title: context.t(info.title)) : null);
  }
}

/// Opens [child] over everything, as the web app's full-screen layers (the craving screen, the
/// celebration, a workout, a game). Back closes it first. [dark] layers get light system icons; a layer
/// that is not [opaque] lets what is under it show through (the celebration's dimmed page).
Future<T?> openLayer<T>(BuildContext context, Widget child, {bool dark = true, bool opaque = true}) {
  final still = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context, rootNavigator: true).push<T>(PageRouteBuilder<T>(
    opaque: opaque,
    transitionDuration: still ? Duration.zero : const Duration(milliseconds: 160),
    reverseTransitionDuration: still ? Duration.zero : const Duration(milliseconds: 160),
    pageBuilder: (context, _, _) => AnnotatedRegion(
      value: dark ? bandBars : pageBars(Theme.of(context).brightness == Brightness.dark),
      child: child,
    ),
    transitionsBuilder: (_, a, _, child) =>
        FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: child),
  ));
}
