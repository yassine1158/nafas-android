import 'package:material_ui/material_ui.dart';

/// The web app's colour tokens (css/base.css), for light and dark.
@immutable
class NafasColors extends ThemeExtension<NafasColors> {
  const NafasColors({
    required this.bg,
    required this.ink,
    required this.muted,
    required this.teal,
    required this.teal2,
    required this.onTeal,
    required this.soft,
    required this.card,
    required this.line,
    required this.coral,
    required this.onCoral,
    required this.band,
    this.bInk = const Color(0xFFF2F6FF),
    this.bMuted = const Color(0xFFC3D3FF),
    this.mint = const Color(0xFF9FE4FF),
  });

  /// Page background.
  final Color bg;

  /// Text.
  final Color ink;

  /// Secondary text.
  final Color muted;

  /// Main colour: buttons, links, the selected tab.
  final Color teal;

  /// A lighter main colour: focus rings, accents.
  final Color teal2;

  /// Text on [teal].
  final Color onTeal;

  /// Soft background of icons and the selected tab.
  final Color soft;

  /// Cards and panels.
  final Color card;

  /// Borders.
  final Color line;

  /// Cravings and slips only.
  final Color coral;

  /// Text on [coral].
  final Color onCoral;

  /// The cobalt band at the top of pages.
  final Color band;

  /// Text on the band (the same in both themes).
  final Color bInk;

  /// Secondary text on the band.
  final Color bMuted;

  /// Sky blue on the band: the dial, milestone beads.
  final Color mint;

  static const light = NafasColors(
    bg: Color(0xFFF4F7FD),
    ink: Color(0xFF0B1533),
    muted: Color(0xFF55617F),
    teal: Color(0xFF1A4FD6),
    teal2: Color(0xFF3B74F0),
    onTeal: Color(0xFFFFFFFF),
    soft: Color(0xFFE6EEFF),
    card: Color(0xFFFFFFFF),
    line: Color(0xFFDDE5F5),
    coral: Color(0xFFE8433A),
    onCoral: Color(0xFFFFFFFF),
    band: Color(0xFF1846D1),
  );

  static const dark = NafasColors(
    bg: Color(0xFF070D1F),
    ink: Color(0xFFE9EFFF),
    muted: Color(0xFF9AA8C9),
    teal: Color(0xFF8FB3FF),
    teal2: Color(0xFF6B98FF),
    onTeal: Color(0xFF061233),
    soft: Color(0xFF13224A),
    card: Color(0xFF0E1833),
    line: Color(0xFF213159),
    coral: Color(0xFFFF7262),
    onCoral: Color(0xFF200604),
    band: Color(0xFF0F2A7A),
  );

  /// The colours of the theme around [context].
  static NafasColors of(BuildContext context) => Theme.of(context).extension<NafasColors>()!;

  List<Color> get _all => [bg, ink, muted, teal, teal2, onTeal, soft, card, line, coral, onCoral, band, bInk, bMuted, mint];

  static NafasColors _from(List<Color> c) => NafasColors(
        bg: c[0], ink: c[1], muted: c[2], teal: c[3], teal2: c[4], onTeal: c[5], soft: c[6], card: c[7],
        line: c[8], coral: c[9], onCoral: c[10], band: c[11], bInk: c[12], bMuted: c[13], mint: c[14],
      );

  @override
  NafasColors copyWith({
    Color? bg,
    Color? ink,
    Color? muted,
    Color? teal,
    Color? teal2,
    Color? onTeal,
    Color? soft,
    Color? card,
    Color? line,
    Color? coral,
    Color? onCoral,
    Color? band,
    Color? bInk,
    Color? bMuted,
    Color? mint,
  }) =>
      NafasColors(
        bg: bg ?? this.bg,
        ink: ink ?? this.ink,
        muted: muted ?? this.muted,
        teal: teal ?? this.teal,
        teal2: teal2 ?? this.teal2,
        onTeal: onTeal ?? this.onTeal,
        soft: soft ?? this.soft,
        card: card ?? this.card,
        line: line ?? this.line,
        coral: coral ?? this.coral,
        onCoral: onCoral ?? this.onCoral,
        band: band ?? this.band,
        bInk: bInk ?? this.bInk,
        bMuted: bMuted ?? this.bMuted,
        mint: mint ?? this.mint,
      );

  @override
  NafasColors lerp(NafasColors? other, double t) {
    if (other == null) return this;
    final a = _all, b = other._all;
    return _from([for (var i = 0; i < a.length; i++) Color.lerp(a[i], b[i], t)!]);
  }

  @override
  bool operator ==(Object other) {
    if (other is! NafasColors) return false;
    final a = _all, b = other._all;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_all);
}

/// Text: Figtree, with IBM Plex Sans Arabic for Arabic letters (--ft).
const textFamily = 'Figtree';
const textFallback = ['IBM Plex Sans Arabic'];

/// Numbers and titles: Sora, with Noto Kufi Arabic for Arabic letters (--fd).
const displayFamily = 'Sora';
const displayFallback = ['Noto Kufi Arabic'];

bool _rtl(BuildContext context) => Directionality.maybeOf(context) == TextDirection.rtl;

/// A title or number in the display font. [tracking] is the CSS letter-spacing in em (h1-h3: -.02em);
/// in Arabic script there is none, and lines are [rtlHeight] high (css/rtl.css: 1.6 for titles and
/// words; numbers, given null, keep [height]).
TextStyle display(BuildContext context, double size,
    {FontWeight weight = FontWeight.w600,
    Color? color,
    double tracking = -.02,
    double height = 1.05,
    double? rtlHeight = 1.6}) {
  final rtl = _rtl(context);
  return TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: displayFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: rtl ? 0 : tracking * size,
    height: rtl ? rtlHeight ?? height : height,
    leadingDistribution: TextLeadingDistribution.even,
  );
}

/// CSS line-height: normal in the display font at [size], as a height: Chromium rounds Sora's ascent
/// (.97 em) and descent (.29 em) each to whole pixels.
double displayNormal(double size) => ((size * .97).roundToDouble() + (size * .29).roundToDouble()) / size;

/// The same for Arabic words, whose letters come from Noto Kufi Arabic (ascent 1.282 em, descent .615 em):
/// its taller line is the one Chromium keeps.
double displayNormalArabic(double size) =>
    ((size * 1.282).roundToDouble() + (size * .615).roundToDouble()) / size;

/// Digits all as wide as each other (font-variant-numeric: tabular-nums), for numbers that tick.
const tabular = [FontFeature.tabularFigures()];

/// Running text in the text font (body: 16 px, line height 1.55).
TextStyle text(BuildContext context, double size,
        {FontWeight weight = FontWeight.w400, Color? color, double height = 1.55}) =>
    TextStyle(
      fontFamily: textFamily,
      fontFamilyFallback: textFallback,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      leadingDistribution: TextLeadingDistribution.even,
    );

/// The app's theme: the web app's colours and fonts, no ripples (a press shrinks the control instead).
ThemeData nafasTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? NafasColors.dark : NafasColors.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.teal,
    onPrimary: c.onTeal,
    primaryContainer: c.soft,
    onPrimaryContainer: c.teal,
    secondary: c.teal2,
    onSecondary: c.onTeal,
    error: c.coral,
    onError: c.onCoral,
    surface: c.card,
    onSurface: c.ink,
    onSurfaceVariant: c.muted,
    outline: c.line,
    outlineVariant: c.line,
  );
  final base = ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: textFamily,
    fontFamilyFallback: textFallback,
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    extensions: [c],
  );
  // The web app has no letter-spacing outside its titles.
  final tt = base.textTheme;
  TextStyle flat(TextStyle? s) => (s ?? const TextStyle()).copyWith(letterSpacing: 0);
  TextStyle body(TextStyle? s, double size, Color color) => flat(s).copyWith(
      fontSize: size, color: color, height: 1.55, leadingDistribution: TextLeadingDistribution.even);
  return base.copyWith(
    textTheme: TextTheme(
      displayLarge: flat(tt.displayLarge),
      displayMedium: flat(tt.displayMedium),
      displaySmall: flat(tt.displaySmall),
      headlineLarge: flat(tt.headlineLarge),
      headlineMedium: flat(tt.headlineMedium),
      headlineSmall: flat(tt.headlineSmall),
      titleLarge: flat(tt.titleLarge),
      titleMedium: flat(tt.titleMedium),
      titleSmall: flat(tt.titleSmall),
      bodyLarge: body(tt.bodyLarge, 16, c.ink),
      bodyMedium: body(tt.bodyMedium, 16, c.ink),
      bodySmall: body(tt.bodySmall, 14, c.muted),
      labelLarge: flat(tt.labelLarge),
      labelMedium: flat(tt.labelMedium),
      labelSmall: flat(tt.labelSmall),
    ),
  );
}
