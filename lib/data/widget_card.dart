/// What the home screen widget draws from: the app writes this card on the phone each time something
/// changes, and the widget works out the days and the money saved from it by itself, hour after hour
/// (android/app/src/main/kotlin/com/nafas/app/WidgetText.kt).
library;

import '../core/core.dart';
import '../core/formats.dart';
import '../core/model.dart';
import '../i18n/i18n.dart';

/// The card for [profile] in [lang] at [now]. Without a profile it only says to open the app.
///
/// With one: when the counter starts ('start'), what each day saves ('perDay' cigarettes, 'perCig' money a
/// cigarette, less the 'slipCigs' smoked since), the label under the days for 0 to 11 days ('words'; 11 is
/// used from 11 on; "smoke-free" until a slip, as on Today, and the card is written again after one), the
/// marks of the days number ('grp', 'minGroup'), how money is written ('money', a [MoneyPattern]), the money
/// line with its {money} slot ('saved'), the SOS button's words ('sos') and the line shown before the start
/// ('starts').
Map<String, Object?> widgetCard({
  required Profile? profile,
  required List<Event> events,
  required int now,
  required I18n i18n,
  required Formats formats,
  required String lang,
}) {
  final p = profile;
  if (p == null) return {'v': 1, 'empty': i18n.t(lang, 'hw.empty')};
  final money = formats.moneyPattern(p.currency, lang);
  final s = computeStats(p, events, now);
  return {
    'v': 1,
    'start': p.quitAt,
    'perDay': p.perDay,
    'slipCigs': s.slipCigs,
    'perCig': p.packPrice / p.perPack,
    'words': [for (var n = 0; n < 12; n++) '${i18n.dayWord(lang, n)} ${i18n.t(lang, daysLabelKey(s))}'],
    'grp': money.grp,
    'minGroup': money.minGroup,
    'money': money.toJson(),
    'saved': i18n.t(lang, 'hw.saved'),
    'sos': i18n.t(lang, 'home.sos'),
    'starts': i18n.t(lang, 'hw.starts', {'date': formats.dateTime(p.quitAt, lang)}),
  };
}
