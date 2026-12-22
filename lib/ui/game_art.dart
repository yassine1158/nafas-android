/// The pictures on the games' cards (js/features/move.js G_ART): the lungs under falling cigarettes, a flask
/// of chemicals between two question marks, and a tick beside a cross. They cover their box as the web's
/// preserveAspectRatio="xMidYMid slice" does; the tick's teal is the theme's mint (css/theme.css: svg
/// [fill="#7fe3c8"]).
library;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'intro_art.dart' show lobePaths;

/// [game]'s picture (one of core.dart's games), over its whole box.
Widget gameArt(String game) =>
    SvgPicture.string(_arts[game]!, fit: BoxFit.cover, excludeFromSemantics: true);

final _arts = {'crush': _crush, 'chem': _chem, 'tf': _tf};

final _crush = '<svg viewBox="0 0 320 168" preserveAspectRatio="xMidYMid slice"><defs>'
    '<radialGradient id="gaL" cx=".45" cy=".45" r=".7"><stop offset="0" stop-color="#ffc9d4"/>'
    '<stop offset=".6" stop-color="#f2899f"/><stop offset="1" stop-color="#c9566f"/></radialGradient>'
    '<linearGradient id="gaF" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f2b468"/>'
    '<stop offset="1" stop-color="#a3601f"/></linearGradient></defs>'
    // The lobes' gradient is on each lobe, not on their group as in G_ART: flutter_svg would paint the
    // windpipe with it too, over the windpipe's own fill.
    '<g transform="translate(108 30) scale(.62)"><path fill="url(#gaL)" d="${lobePaths[0]}"/>'
    '<path fill="url(#gaL)" d="${lobePaths[1]}"/><rect x="93" y="0" width="14" height="60" rx="6" fill="#f1d9d4"/>'
    '</g>'
    '<g transform="translate(206 44) rotate(28)"><rect x="-44" y="-7" width="60" height="14" fill="#f6f3ec"/>'
    '<rect x="16" y="-7" width="26" height="14" rx="3" fill="url(#gaF)"/>'
    '<rect x="-50" y="-7" width="7" height="14" fill="#6b6b6b"/>'
    '<circle cx="-50" cy="0" r="10" fill="#ff8a4c" opacity=".45"/></g>'
    '<g transform="translate(86 78) rotate(-24)"><rect x="-30" y="-6" width="40" height="12" fill="#f6f3ec"/>'
    '<rect x="10" y="-6" width="20" height="12" rx="3" fill="url(#gaF)"/>'
    '<rect x="-35" y="-6" width="6" height="12" fill="#6b6b6b"/></g>'
    '<path d="M90 42l10 6M106 34l2 12M76 50l12 2" stroke="#ffd36b" stroke-width="3" stroke-linecap="round"/>'
    '<path d="M254 116c0-10 10-12 10-20M264 120c0-8 8-10 8-17" stroke="rgba(255,255,255,.25)"'
    ' stroke-width="4" fill="none" stroke-linecap="round"/></svg>';

const _chem = '<svg viewBox="0 0 320 168" preserveAspectRatio="xMidYMid slice"><defs>'
    '<linearGradient id="gaQ" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#b6f36b"/>'
    '<stop offset="1" stop-color="#4fae3a"/></linearGradient></defs><g transform="translate(160 20)">'
    '<path d="M-14 0h28v44l40 74a12 12 0 0 1-10 18h-88a12 12 0 0 1-10-18l40-74z"'
    ' fill="rgba(255,255,255,.14)" stroke="rgba(255,255,255,.55)" stroke-width="3"/>'
    '<path d="M-35 78h70l18 34a12 12 0 0 1-10 18h-86a12 12 0 0 1-10-18z" fill="url(#gaQ)" opacity=".9"/>'
    '<rect x="-18" y="-6" width="36" height="9" rx="4" fill="rgba(255,255,255,.55)"/>'
    '<circle cx="-12" cy="98" r="5" fill="rgba(255,255,255,.5)"/>'
    '<circle cx="10" cy="110" r="3.5" fill="rgba(255,255,255,.5)"/>'
    '<circle cx="4" cy="64" r="4" fill="rgba(182,243,107,.7)"/>'
    '<circle cx="-6" cy="46" r="3" fill="rgba(182,243,107,.55)"/></g>'
    '<g transform="translate(66 108)" fill="#ffd36b"><circle r="18" fill="rgba(255,211,107,.16)"/>'
    '<path d="M-6-8a6 6 0 1 1 6 6v4M0 9v1" stroke="#ffd36b" stroke-width="3.4" fill="none"'
    ' stroke-linecap="round"/></g><g transform="translate(254 62)">'
    '<circle r="16" fill="rgba(255,138,92,.2)"/>'
    '<path d="M-6-9a6 6 0 1 1 6 6v4M0 8v1" stroke="#ff9b85" stroke-width="3.2" fill="none"'
    ' stroke-linecap="round"/></g></svg>';

const _tf = '<svg viewBox="0 0 320 168" preserveAspectRatio="xMidYMid slice"><g transform="translate(112 84)">'
    '<circle r="40" fill="#9fe4ff"/>'
    '<path d="M-17 1l11 11 23-25" stroke="#03241f" stroke-width="9" fill="none" stroke-linecap="round"'
    ' stroke-linejoin="round"/></g><g transform="translate(208 84)"><circle r="40" fill="#ff7a5f"/>'
    '<path d="M-14-14l28 28M14-14l-28 28" stroke="#2a0b05" stroke-width="9" stroke-linecap="round"/></g>'
    '<circle cx="60" cy="40" r="6" fill="rgba(255,255,255,.18)"/>'
    '<circle cx="270" cy="132" r="8" fill="rgba(255,255,255,.12)"/>'
    '<circle cx="160" cy="26" r="4" fill="rgba(255,255,255,.2)"/></svg>';
