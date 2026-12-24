/// Reminders and the home screen widget in the app: the question after a promise, and their two panels in
/// the settings. Only with a phone (PhoneScope).
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/app_store.dart';
import '../data/phone.dart';
import 'pickers.dart';
import 'scope.dart';
import 'theme.dart';
import 'toast.dart';
import 'widgets.dart';

/// After a promise: 700 ms later, when the promise has shown, asks once whether to remind (with a phone,
/// never asked, reminders off). Not over another window: then a later promise asks.
void askRemindersSoon(BuildContext context) {
  final store = NafasScope.read(context).store;
  if (PhoneScope.maybeOf(context) == null || store.reminders.asked || store.reminders.on) return;
  final nav = Navigator.of(context, rootNavigator: true);
  Timer(const Duration(milliseconds: 700), () {
    final r = store.reminders;
    if (!nav.mounted || nav.canPop() || r.asked || r.on || store.profile == null) return;
    unawaited(_ask(nav.context, store));
  });
}

Future<void> _ask(BuildContext context, AppStore store) async {
  final yes = await showNDialog<bool>(context, (context) {
    final c = NafasColors.of(context);
    return NDialog(
      key: const Key('remAsk'),
      title: context.t('rem.ask.t'),
      children: [
        Text(context.t('rem.ask.b'), style: text(context, 16, color: c.muted)),
        // One above the other, as in the slip window: side by side, some languages break their words.
        NButton(
          key: const Key('remAskYes'),
          label: context.t('rem.ask.yes'),
          onPressed: () => Navigator.pop(context, true),
        ),
        NButton(
          key: const Key('remAskNo'),
          label: context.t('rem.ask.no'),
          kind: ButtonKind.ghost,
          onPressed: () => Navigator.pop(context, false),
        ),
      ],
    );
  });
  if (!context.mounted) return;
  if (yes == true) {
    await turnRemindersOn(context);
  } else {
    // Not now, or Back: never asked again; the settings have the switch.
    unawaited(store.setReminders(store.reminders.copyWith(asked: true)));
  }
}

/// Asks the phone, then saves reminders on when it allows them (off when not), asked either way, and
/// says which. True when they are on.
Future<bool> turnRemindersOn(BuildContext context) async {
  final phone = PhoneScope.maybeOf(context);
  if (phone == null) return false;
  final store = NafasScope.read(context).store;
  var ok = false;
  try {
    ok = await phone.askNotifications();
  } catch (e) {
    debugPrint('Nafas could not ask for notifications: $e');
  }
  unawaited(store.setReminders(store.reminders.copyWith(on: ok, asked: true)));
  if (context.mounted) showToast(context, context.t(ok ? 'rem.on' : 'rem.denied'));
  return ok;
}

/// Reminders in the settings: the switch, what comes, the daily time while they are on, and, when the
/// phone blocks them, a way to its settings. The switch is on only while reminders can come.
class RemindersPanel extends StatefulWidget {
  const RemindersPanel({super.key});

  @override
  State<RemindersPanel> createState() => _RemindersPanelState();
}

class _RemindersPanelState extends State<RemindersPanel> with WidgetsBindingObserver {
  /// What the phone says, read again each time the person comes back (from its settings, say); null
  /// until it answers.
  bool? _allowed;

  /// The phone said no to the switch.
  bool _refused = false;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_read());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_read());
  }

  Future<void> _read() async {
    final phone = PhoneScope.maybeOf(context);
    if (phone == null) return;
    try {
      final ok = await phone.notificationsAllowed();
      if (mounted) setState(() => _allowed = ok);
    } catch (e) {
      debugPrint('Nafas could not read the notification setting: $e');
    }
  }

  Future<void> _switch(bool on) async {
    final store = NafasScope.read(context).store;
    if (!on) {
      unawaited(store.setReminders(store.reminders.copyWith(on: false, asked: true)));
      return;
    }
    if (_asking) return;
    _asking = true;
    final ok = await turnRemindersOn(context);
    _asking = false;
    if (mounted) {
      setState(() {
        _allowed = ok;
        _refused = !ok;
      });
    }
  }

  Future<void> _pickTime() async {
    final store = NafasScope.read(context).store;
    final at = store.reminders.at;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: at ~/ 60, minute: at % 60),
    );
    if (time == null || !mounted) return;
    unawaited(store.setReminders(store.reminders.copyWith(at: time.hour * 60 + time.minute)));
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final r = NafasScope.of(context).store.reminders;
    final allowed = _allowed ?? true;
    final on = r.on && allowed;
    final blocked = _allowed == false && (r.on || _refused);
    return Panel(
      key: const Key('remPanel'),
      children: [
        PanelHeading(context.t('rem.t'), key: const Key('remT')),
        MergeSemantics(
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => unawaited(_switch(!on)),
                  child: Text(
                    context.t('rem.switch'),
                    style: text(context, 16, weight: FontWeight.w600, color: c.ink),
                  ),
                ),
              ),
              Switch(
                key: const Key('remOn'),
                value: on,
                onChanged: (v) => unawaited(_switch(v)),
                // The theme's outline is the cards' faint line: off, the switch takes the muted ink to be seen.
                thumbColor: WidgetStateProperty.resolveWith(
                  (s) => s.contains(WidgetState.selected) ? c.onTeal : c.muted,
                ),
                trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.teal : c.bg),
                trackOutlineColor: WidgetStateProperty.resolveWith(
                  (s) => s.contains(WidgetState.selected) ? Colors.transparent : c.muted,
                ),
              ),
            ],
          ),
        ),
        Text(context.t('rem.note'), style: text(context, 16, color: c.muted)),
        if (on)
          NField(
            key: const Key('f-remAt'),
            label: context.t('rem.at'),
            child: _AtButton(key: const Key('remAt'), minutes: r.at, onTap: _pickTime),
          ),
        if (blocked) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              context.t('rem.blocked'),
              key: const Key('remBlocked'),
              style: text(context, 15, weight: FontWeight.w500, color: c.coral),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: NButton(
              key: const Key('remOpen'),
              label: context.t('rem.open'),
              kind: ButtonKind.ghost,
              onPressed: () => _quietly(context, (phone) => phone.openNotificationSettings()),
            ),
          ),
        ],
      ],
    );
  }
}

/// Asks the phone for [call]; a phone that cannot (no settings page, no home screen to pin to) changes
/// nothing in the app.
void _quietly(BuildContext context, Future<void> Function(Phone phone) call) {
  final phone = PhoneScope.maybeOf(context);
  if (phone == null) return;
  unawaited(call(phone).catchError((Object e) => debugPrint('Nafas: the phone said no: $e')));
}

/// The daily time, looking like an input; tapping it opens the clock.
class _AtButton extends StatelessWidget {
  const _AtButton({super.key, required this.minutes, required this.onTap});

  final int minutes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    const radius = BorderRadius.all(Radius.circular(12));
    return Pressable(
      onTap: onTap,
      radius: radius,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        alignment: AlignmentDirectional.centerStart,
        decoration: BoxDecoration(
          color: c.bg,
          border: Border.all(color: c.line),
          borderRadius: radius,
        ),
        child: Text(time, style: nInputText(context)),
      ),
    );
  }
}

/// The home screen widget in the settings, where the home screen can take it from the app.
class WidgetPanel extends StatelessWidget {
  const WidgetPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return Panel(
      key: const Key('wPanel'),
      children: [
        PanelHeading(context.t('hw.t'), key: const Key('wT')),
        Text(context.t('hw.note'), style: text(context, 16, color: c.muted)),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: NButton(
            key: const Key('wAdd'),
            label: context.t('hw.add'),
            kind: ButtonKind.ghost,
            onPressed: () => _quietly(context, (phone) => phone.pinWidget()),
          ),
        ),
      ],
    );
  }
}
