/// The web app's icons, drawn from the same SVG it had inline (index.html).
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The SVG sources. Each draws in `currentColor`, which [Svg] sets.
abstract final class Glyph {
  static const _line = 'fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"';

  // The bottom bar's tabs.
  static const home = '<svg viewBox="0 0 24 24" $_line><circle cx="12" cy="12" r="8.5" stroke-dasharray="40 14" '
      'transform="rotate(-90 12 12)"/><circle cx="12" cy="12" r="3"/></svg>';
  static const health = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M12 4v6M12 10c-1.5 1.2-3 '
      '2-4 2M12 10c1.5 1.2 3 2 4 2"/><path d="M10 7c-3-1-6 3-6 8 0 3 1.5 5 4 5 2 0 3-1.5 3-4M14 7c3-1 6 3 6 8 0 3-1.5 '
      '5-4 5-2 0-3-1.5-3-4"/></svg>';
  static const community = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M4 5.5h11a2 2 0 0 1 2 '
      '2V13a2 2 0 0 1-2 2H9l-4 3.5V15H4a2 2 0 0 1-2-2V7.5a2 2 0 0 1 2-2z"/><path d="M17 9h3a2 2 0 0 1 2 2v5a2 2 0 0 '
      '1-2 2h-1v3l-3.5-3H12"/></svg>';
  static const move = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><circle cx="14" cy="4.5" r="2"/>'
      '<path d="M6 10.5l3.5-2.5 4 1.5 2 3.5 3 .5M9.5 8l-1.5 6 4 2.5-1 4.5M8 14l-3.5 5"/></svg>';
  static const me = '<svg viewBox="0 0 24 24" $_line><circle cx="12" cy="8" r="3.6"/><path d="M5 20c.8-3.6 3.6-5.5 '
      '7-5.5s6.2 1.9 7 5.5"/></svg>';

  /// The logo: a ring with a gap, around a soft dot.
  static const brand = '<svg viewBox="0 0 32 32"><circle cx="16" cy="16" r="13" fill="none" stroke="currentColor" '
      'stroke-width="3" stroke-dasharray="62 20" stroke-linecap="round" transform="rotate(-90 16 16)"/>'
      '<circle cx="16" cy="16" r="6" fill="currentColor" opacity=".45"/></svg>';

  /// The sub-page bar's arrow; it points the other way in right-to-left languages.
  static const back = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" '
      'stroke-linecap="round" stroke-linejoin="round"><path d="M15 5l-7 7 7 7"/></svg>';

  /// The intro's language button (index.html #introLang).
  static const globe = '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.8"><circle cx="10" '
      'cy="10" r="8"/><path d="M2 10h16M10 2c2.4 2.2 3.4 5 3.4 8s-1 5.8-3.4 8c-2.4-2.2-3.4-5-3.4-8s1-5.8 '
      '3.4-8z"/></svg>';

  /// The arrow of a button that opens a list (the currency button).
  static const chevronDown = '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2" '
      'stroke-linecap="round" stroke-linejoin="round"><path d="M6 8l4 4 4-4"/></svg>';

  /// The heart in the promise circle.
  static const heart = '<svg viewBox="0 0 40 40" fill="none" stroke="currentColor" stroke-width="3" '
      'stroke-linecap="round" stroke-linejoin="round"><path d="M20 34C9 26 4 20 4 13.5 4 9 7.5 6 11.6 6c3.6 0 6.4 2 '
      '8.4 5 2-3 4.8-5 8.4-5C32.5 6 36 9 36 13.5 36 20 31 26 20 34z"/></svg>';

  // Today's numbers under the dial (.hstats).
  static const avoided = '<svg viewBox="0 0 24 24" $_line><rect x="2.5" y="13" width="14" height="4.5" rx="1"/>'
      '<path d="M19 13v4.5M21.5 13v4.5M4 4l16 16"/></svg>';
  static const resisted = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M12 3l7 3v5c0 4.5-3 8-7 '
      '10-4-2-7-5.5-7-10V6z"/><path d="M8.5 12l2.5 2.5 4.5-5"/></svg>';
  static const streak = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M5 19c0-8 6-13 14-14-1 '
      '8-6 14-14 14z"/><path d="M5 19l7-7"/></svg>';

  /// The craving button's target.
  static const sos = '<svg viewBox="0 0 26 26" $_line><circle cx="13" cy="13" r="10.5"/><circle cx="13" cy="13" '
      'r="5.5"/></svg>';

  /// The word of the day's sun.
  static const sun = '<svg viewBox="0 0 34 34" fill="none" stroke="currentColor" stroke-width="2.4" '
      'stroke-linecap="round"><circle cx="17" cy="17" r="6.5"/><path d="M17 2.5v4M17 27.5v4M2.5 17h4M27.5 17h4M6.7 '
      '6.7l2.9 2.9M24.4 24.4l2.9 2.9M6.7 27.3l2.9-2.9M24.4 9.6l2.9-2.9"/></svg>';

  // Today's shortcuts (.tiles); the health one is the tab's.
  static const money = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><rect x="2.5" y="6" width="19" '
      'height="12" rx="2.5"/><circle cx="12" cy="12" r="2.8"/><path d="M6 9.5v5M18 9.5v5"/></svg>';
  static const progress = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><rect x="4" y="4" width="16" '
      'height="16" rx="3"/><path d="M4 9h16M9 4v16M14.5 4v16"/></svg>';
  static const badge = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><circle cx="12" cy="9" r="5.5"/>'
      '<path d="M8.5 13.5 7 21l5-2.5 5 2.5-1.5-7.5"/></svg>';

  /// The life won back: a heart with a pulse.
  static const life = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M12 20.5C6 16.4 3 13 3 9.3 '
      '3 6.6 5 4.5 7.6 4.5c1.8 0 3.3 1 4.4 2.6 1.1-1.6 2.6-2.6 4.4-2.6C19 4.5 21 6.6 21 9.3c0 3.7-3 7.1-9 '
      '11.2z"/><path d="M7 11h2.6l1.4-2.6 2 5 1.4-2.4H17"/></svg>';

  /// The promise kept today: a filled circle with a check in [check]'s colour.
  static String done(Color check) => '<svg viewBox="0 0 20 20"><circle cx="10" cy="10" r="10" fill="currentColor"/>'
      '<path d="M5.5 10.3l3 3 6-6.6" fill="none" stroke="${_hex(check)}" stroke-width="2.2" stroke-linecap="round" '
      'stroke-linejoin="round"/></svg>';

  static String _hex(Color c) =>
      '#${[c.r, c.g, c.b].map((v) => (v * 255).round().toRadixString(16).padLeft(2, '0')).join()}';

  /// The × that closes a full-screen layer (.close).
  static const close = '<svg viewBox="0 0 18 18"><path d="M3 3l12 12M15 3L3 15" stroke="currentColor" '
      'stroke-width="2" stroke-linecap="round"/></svg>';

  /// The tick of a win (.winI): a craving beaten, a workout done.
  static const win = '<svg viewBox="0 0 24 24"><path d="M5.5 12.5l4 4 9-9.5" fill="none" stroke="currentColor" '
      'stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"/></svg>';

  /// The tick of something reached (base.js CHECK): a health milestone.
  static const check = '<svg viewBox="0 0 20 20"><path d="M4.5 10.5l3.5 3.5 7.5-8" fill="none" '
      'stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/></svg>';

  /// The arrow at the end of a card that opens a page (.mC); it points the other way right to left.
  static const next = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M9 5l7 7-7 7"/></svg>';

  // Me's rows (#me .menu .mI); progress, badge and me are above, triggers is the symptoms' bolt.
  static const camera = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><rect x="3" y="5" width="18" '
      'height="15" rx="3"/><circle cx="12" cy="12.5" r="3.5"/><path d="M8.5 5l1.5-2h4l1.5 2"/></svg>';
  static const journal = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M6 3h11a2 2 0 0 1 2 '
      '2v16H7a2 2 0 0 1-2-2V4a1 1 0 0 1 1-1z"/><path d="M9 8h6M9 12h6M9 16h3"/></svg>';
  static const send = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M21 3 10.5 13.5M21 3l-6.5 '
      '18-4-7.5L3 9.5z"/></svg>';
  /// The inbox's note: messages are sealed end to end (index.html .note.lock).
  static const lock = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><rect x="5" y="11" width="14" '
      'height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/></svg>';
  /// The moderators' row in Me (#meMod).
  static const shield = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M12 3l7 3v5c0 4.5-3 '
      '8-7 10-4-2-7-5.5-7-10V6z"/></svg>';
  static const doctor = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M12 3l2.2 1.6 2.7-.2.9 '
      '2.6 2.3 1.5-.8 2.6.8 2.6-2.3 1.5-.9 2.6-2.7-.2L12 20l-2.2-1.6-2.7.2-.9-2.6-2.3-1.5.8-2.6-.8-2.6 2.3-1.5.9-2.6 '
      '2.7.2z"/><path d="M8.8 11.8l2.2 2.2 4.4-4.6"/></svg>';
  static const reasons = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M12 20.5C6 16.4 3 13 3 '
      '9.3 3 6.6 5 4.5 7.6 4.5c1.8 0 3.3 1 4.4 2.6 1.1-1.6 2.6-2.6 4.4-2.6C19 4.5 21 6.6 21 9.3c0 3.7-3 7.1-9 '
      '11.2z"/></svg>';
  static const settings = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><circle cx="12" cy="12" r="3"/>'
      '<path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 '
      '1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 '
      '0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 '
      '2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 '
      '1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 '
      '0 0 0-1.5 1z"/></svg>';

  /// The face in place of a photo (#selfiePrev, base.js FACE): Me's picture before there is a profile
  /// picture.
  static const face = '<svg viewBox="0 0 44 44" fill="none" stroke="currentColor" stroke-width="2.2" '
      'stroke-linecap="round"><circle cx="22" cy="22" r="17"/><circle cx="16" cy="19" r="1.6" fill="currentColor"/>'
      '<circle cx="28" cy="19" r="1.6" fill="currentColor"/><path d="M15.5 27c3.6 3.4 9.4 3.4 13 0"/></svg>';

  /// The journal's delete button (base.js BIN).
  static const bin = '<svg viewBox="0 0 20 20"><path d="M4 6h12M8 6V4h4v2M6 6l1 10h6l1-10" fill="none" '
      'stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>';

  /// A heartbeat: the card to the withdrawal symptoms.
  static const pulse = '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M3 12h4l2.5-6 4 12 '
      '2.5-6H21"/></svg>';

  /// The withdrawal symptoms (#symptoms .symI).
  static const symptoms = {
    'irritable': '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M13 2 5 13h6l-1 9 '
        '8-11h-6z"/></svg>',
    'sleep': '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M20 14.5A8.5 8.5 0 0 1 9.5 4a8.5 '
        '8.5 0 1 0 10.5 10.5z"/></svg>',
    'hunger': '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M12 7c-1-2.5-3-3.5-5-3M12 7c-4-2-8 '
        '0-8 5 0 4.5 3 9 5.5 9 1.2 0 1.6-.6 2.5-.6s1.3.6 2.5.6C17 21 20 16.5 20 12c0-5-4-7-8-5z"/></svg>',
    'cough': '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M3 9h11a3 3 0 1 0-3-3M3 13h15a3 3 0 '
        '1 1-3 3M3 17h7"/></svg>',
    'focus': '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><circle cx="12" cy="12" r="8.5"/><circle '
        'cx="12" cy="12" r="4.5"/><circle cx="12" cy="12" r=".8" fill="currentColor"/></svg>',
    'mood': '<svg viewBox="0 0 24 24" $_line stroke-linejoin="round"><path d="M7 18h10a4.5 4.5 0 0 0 .6-9A6 6 0 0 '
        '0 6 10.2 4 4 0 0 0 7 18z"/></svg>',
  };

  static const _trig = 'fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" '
      'stroke-linejoin="round"';

  /// What set off a craving or a slip (base.js TRIG_IC).
  static const triggers = {
    'coffee': '<svg viewBox="0 0 20 20" $_trig><path d="M3.5 8h10v4.5a4 4 0 0 1-4 4h-2a4 4 0 0 1-4-4z"/><path '
        'd="M13.5 9h1.3a2.4 2.4 0 0 1 0 4.8h-1.3M7 3v2.2M10 3v2.2"/></svg>',
    'meal': '<svg viewBox="0 0 20 20" $_trig><path d="M5 3v5a2 2 0 0 0 4 0V3M7 8v9M14 17V3c2 1.2 3 3.4 3 '
        '6.5h-3"/></svg>',
    'stress': '<svg viewBox="0 0 20 20" $_trig><path d="M11 2 4.5 11H9l-1 7 6.5-9H10z"/></svg>',
    'alcohol': '<svg viewBox="0 0 20 20" $_trig><path d="M6 3h8l-.4 3.8a3.6 3.6 0 0 1-7.2 0z"/><path '
        'd="M10 10.4V16M7 17h6"/></svg>',
    'friends': '<svg viewBox="0 0 20 20" $_trig><circle cx="7" cy="7" r="2.6"/><circle cx="13.8" cy="7.6" '
        'r="2.1"/><path d="M2.5 16.5c.5-3 2.2-4.6 4.5-4.6s4 1.6 4.5 4.6M12.2 12.2c2.6-.5 4.7 1 5.3 4.3"/></svg>',
    'bored': '<svg viewBox="0 0 20 20" $_trig><path d="M5 3h10M5 17h10M6 3c0 4 4 5 4 7s-4 3-4 7M14 3c0 4-4 5-4 '
        '7s4 3 4 7"/></svg>',
    'driving': '<svg viewBox="0 0 20 20" $_trig><circle cx="10" cy="10" r="7"/><circle cx="10" cy="10" '
        'r="1.8"/><path d="M3.4 9h4.8M11.8 9h4.8M10 11.8V17"/></svg>',
    'morning': '<svg viewBox="0 0 20 20" $_trig><path d="M2.5 15h15M6 15a4 4 0 0 1 8 0M10 4v3M4.3 8.3l1.6 1.6M15.7 '
        '8.3l-1.6 1.6"/></svg>',
  };

  /// The workout routines (move.js R_IC).
  static const routines = {
    'craving': '<svg viewBox="0 0 20 20" $_trig><path d="M11 2 4.5 11H9l-1 7 6.5-9H10z"/></svg>',
    'lungs': '<svg viewBox="0 0 20 20" $_trig><path d="M10 2.5v5M10 7.5c-1 1-2.2 1.6-3 1.6M10 7.5c1 1 2.2 1.6 3 '
        '1.6"/><path d="M8.3 5.5C6 4.8 3 7.6 3 12.2c0 2.6 1.2 4.3 3.2 4.3 1.7 0 2.5-1.3 2.5-3.3M11.7 5.5C14 4.8 17 7.6 '
        '17 12.2c0 2.6-1.2 4.3-3.2 4.3-1.7 0-2.5-1.3-2.5-3.3"/></svg>',
    'anywhere': '<svg viewBox="0 0 20 20" $_trig><rect x="3" y="4" width="14" height="9" rx="1.6"/><path '
        'd="M7 17h6M10 13v4"/></svg>',
    'morning': '<svg viewBox="0 0 20 20" $_trig><circle cx="10" cy="10" r="3.4"/><path d="M10 2.5v1.8M10 '
        '15.7v1.8M2.5 10h1.8M15.7 10h1.8M4.7 4.7l1.3 1.3M14 14l1.3 1.3M4.7 15.3 6 14M14 6l1.3-1.3"/></svg>',
  };

  /// The games (move.js G_IC): save your lungs, what's in a cigarette, true or false.
  static const games = {
    'crush': '<svg viewBox="0 0 20 20" $_trig><path d="M3 13.5h10.5v2.5H3z"/><path d="M13.5 13.5H17v2.5h-3.5"/><path '
        'd="M5 10.5c0-2 2-2 2-4s-1.5-2.5-1.5-4M9 10.5c0-2 2-2 2-4"/></svg>',
    'chem': '<svg viewBox="0 0 20 20" $_trig><path d="M7.5 2.5h5M8.5 2.5v5.2L3.8 15a1.6 1.6 0 0 0 1.4 2.5h9.6a1.6 '
        '1.6 0 0 0 1.4-2.5l-4.7-7.3V2.5"/><path d="M5.8 12h8.4"/></svg>',
    'tf': '<svg viewBox="0 0 20 20" $_trig><path d="M3 6.5l2 2 3.5-4M11.5 4.5l5 5M16.5 4.5l-5 5"/><path '
        'd="M3 13.5h14M3 16.5h9"/></svg>',
  };

  /// A life in "Save your lungs" (games.js HEART).
  static const solidHeart = '<svg viewBox="0 0 24 24"><path fill="currentColor" d="M12 21C6 16.6 2.5 13.2 2.5 9.1 2.5 '
      '6.3 4.7 4 7.4 4c1.9 0 3.6 1 4.6 2.7C13 5 14.7 4 16.6 4c2.7 0 4.9 2.3 4.9 5.1 0 4.1-3.5 7.5-9.5 11.9z"/></svg>';

  /// A quiz's streak of right answers (games.js FLAME).
  static const flame = '<svg viewBox="0 0 20 20"><path fill="currentColor" d="M10.6 1.5c.4 2.6-1 4-2.3 5.4C7 8.3 5.5 '
      '9.9 5.5 12.4a4.5 4.5 0 0 0 9 0c0-1.7-.7-3-1.5-4-.1 1.2-.7 2.1-1.6 2.4.6-2.9-.1-6.6-.8-9.3z"/></svg>';

  /// A quiz question's time (games.js CLOCK).
  static const clock = '<svg viewBox="0 0 20 20"><circle cx="10" cy="11" r="6.5" fill="none" stroke="currentColor" '
      'stroke-width="1.8"/><path d="M10 7.5V11l2.2 1.6M8 2.5h4" fill="none" stroke="currentColor" stroke-width="1.8" '
      'stroke-linecap="round"/></svg>';

  /// The games corner's link: a game pad.
  static const gamepad = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" '
      'stroke-linecap="round" stroke-linejoin="round"><rect x="2.5" y="7" width="19" height="11" rx="5"/><path '
      'd="M7.5 10.5v4M5.5 12.5h4M15.5 11.5h.01M18 13.5h.01"/></svg>';

  // The community's icons (js/community/data.js), drawn as base.js ic() draws: 1.7 px round lines on 20 px.
  static const _ic = '<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.7" '
      'stroke-linecap="round" stroke-linejoin="round">';
  static const _heartPath = 'M10 17C5 13.4 2.5 10.8 2.5 7.6c0-2.2 1.7-4 3.8-4 1.5 0 2.9.8 3.7 2.2.8-1.4 2.2-2.2 '
      '3.7-2.2 2.1 0 3.8 1.8 3.8 4 0 3.2-2.5 5.8-7.5 9.4z';

  /// A cheer to give (HEART_O), and given (HEART_F).
  static const heartLine = '$_ic<path d="$_heartPath"/></svg>';
  static const heartFull = '<svg viewBox="0 0 20 20"><path fill="currentColor" d="$_heartPath"/></svg>';

  /// Report (FLAG_I).
  static const flag = '$_ic<path d="M4.5 17.5V3.5M4.5 4h10l-2 3.5 2 3.5h-10"/></svg>';

  /// Block someone: a circle struck through.
  static const block = '$_ic<circle cx="10" cy="10" r="7.2"/><path d="M4.9 15.1 15.1 4.9"/></svg>';

  /// Comment (CMT_I).
  static const comment = '$_ic<path d="M17 9.6c0 3.6-3.1 6.4-7 6.4-1 0-1.9-.2-2.8-.5L3 17l1.2-3.4C3.4 12.5 3 11.1 3 '
      '9.6 3 6 6.1 3.2 10 3.2s7 2.8 7 6.4z"/></svg>';

  /// Share, and a message (SHARE_I).
  static const share = '$_ic<path d="M17.5 2.5 8.7 11.3M17.5 2.5l-5.4 15-3.4-6.2-6.2-3.4z"/></svg>';

  /// Save (SAVE_O), and saved (SAVE_F).
  static const saveLine = '$_ic<path d="M5 2.8h10v14.4l-5-4-5 4z"/></svg>';
  static const saveFull = '<svg viewBox="0 0 20 20"><path d="M5 2.8h10v14.4l-5-4-5 4z" fill="currentColor" '
      'stroke="currentColor" stroke-width="1.7" stroke-linejoin="round"/></svg>';

  /// More (MORE_I): three dots.
  static const more = '<svg viewBox="0 0 20 20"><circle cx="4" cy="10" r="1.7" fill="currentColor"/><circle cx="10" '
      'cy="10" r="1.7" fill="currentColor"/><circle cx="16" cy="10" r="1.7" fill="currentColor"/></svg>';

  /// A person: their profile.
  static const person = '$_ic<circle cx="10" cy="7" r="3.2"/><path d="M4 17c.7-3.2 3.2-4.8 6-4.8s5.3 1.6 6 4.8"/>'
      '</svg>';

  /// Smoke-free days on a profile (LEAF_I).
  static const leaf = '$_ic<path d="M4 16c0-7 5-11 12-12-1 7-5 12-12 12z"/><path d="M4 16l6-6"/></svg>';

  /// The magnifier in explore's search box (index.html label.search).
  static const search = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" '
      'stroke-linecap="round" stroke-linejoin="round"><circle cx="10.5" cy="10.5" r="6.5"/>'
      '<path d="M20.5 20.5 15.5 15.5"/></svg>';

  static const tabs = {'home': home, 'health': health, 'community': community, 'move': move, 'me': me};
}

/// One of the [Glyph]s, [size] wide and high, in [color]. Hidden from screen readers: the control
/// around it carries the words.
class Svg extends StatelessWidget {
  const Svg(this.source, {super.key, required this.size, required this.color, this.mirror = false});

  final String source;
  final double size;
  final Color color;

  /// Flipped left to right in right-to-left languages.
  final bool mirror;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
        source,
        width: size,
        height: size,
        matchTextDirection: mirror,
        excludeFromSemantics: true,
        theme: SvgTheme(currentColor: color),
      );
}
