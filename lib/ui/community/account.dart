/// The community account card (js/community/account.js): on the feed until you are signed in, create an
/// account or sign in with an email and a password, or get a link to choose a new password. And in the
/// settings, who is signed in, with a way out, and a way to delete the account.
library;

import 'package:material_ui/material_ui.dart';

import '../../community/community.dart';
import '../pickers.dart';
import '../scope.dart';
import '../theme.dart';
import '../widgets.dart';
import 'people.dart' show autoDir;

class AccountCard extends StatefulWidget {
  const AccountCard({super.key});

  @override
  State<AccountCard> createState() => _AccountCardState();
}

class _AccountCardState extends State<AccountCard> {
  final _email = TextEditingController(), _pass = TextEditingController();
  final _emailFocus = FocusNode(), _passFocus = FocusNode();
  var _mode = 'up', _busy = false, _msg = '', _bad = false;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _emailFocus.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  void _say(String key, {required bool bad}) => setState(() {
        _msg = key;
        _bad = bad;
      });

  /// The email box's address, if it looks like one; else says so and puts the focus there.
  String? _emailOrSay() {
    final email = _email.text.trim();
    if (Community.emailOk(email)) return email;
    _say('acc.badEmail', bad: true);
    _emailFocus.requestFocus();
    return null;
  }

  Future<void> _submit() async {
    if (_busy) return;
    final up = _mode == 'up', pass = _pass.text;
    final email = _emailOrSay();
    if (email == null) return;
    if (pass.isEmpty || (up && pass.length < 8)) {
      _say(up ? 'acc.weak' : '', bad: true);
      _passFocus.requestFocus();
      return;
    }
    setState(() {
      _busy = true;
      _msg = '';
    });
    final com = NafasScope.read(context).community;
    final said = await (up ? com.signUp(email, pass) : com.signIn(email, pass));
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (said == null) {
        _pass.clear();
        _msg = '';
      } else {
        _msg = said;
        _bad = true;
      }
    });
  }

  Future<void> _forgot() async {
    if (_busy) return;
    final email = _emailOrSay();
    if (email == null) return;
    setState(() {
      _busy = true;
      _msg = '';
    });
    final said = await NafasScope.read(context).community.forgot(email);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _msg = said;
      _bad = said != 'acc.resetSent';
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final up = _mode == 'up';
    return AutofillGroup(
      child: Panel(key: const Key('acForm'), children: [
        PanelHeading(context.t('acc.title')),
        Text(context.t('acc.sub'), style: text(context, 16, color: c.muted)),
        Seg(
          keyPrefix: 'acMode',
          items: [('up', context.t('acc.up')), ('in', context.t('acc.in'))],
          value: _mode,
          onChanged: (m) {
            if (_busy) return;
            setState(() {
              _mode = m;
              _msg = '';
            });
          },
        ),
        NField(
          label: context.t('acc.email'),
          focus: _emailFocus,
          child: TextField(
            key: const Key('acEmail'),
            controller: _email,
            focusNode: _emailFocus,
            keyboardType: TextInputType.emailAddress,
            textDirection: TextDirection.ltr,
            autocorrect: false,
            enableSuggestions: false,
            autofillHints: const [AutofillHints.email],
            inputFormatters: const [Utf16Limit(254)],
            textInputAction: TextInputAction.next,
            onSubmitted: (_) => _passFocus.requestFocus(),
            decoration: nInput(context),
            style: nInputText(context),
          ),
        ),
        NField(
          label: context.t('acc.pass'),
          focus: _passFocus,
          after: up ? context.t('acc.passHint') : null,
          afterKey: const Key('acHint'),
          child: TextField(
            key: const Key('acPass'),
            controller: _pass,
            focusNode: _passFocus,
            obscureText: true,
            textDirection: TextDirection.ltr,
            autocorrect: false,
            enableSuggestions: false,
            autofillHints: [up ? AutofillHints.newPassword : AutofillHints.password],
            inputFormatters: const [Utf16Limit(128)],
            textInputAction: TextInputAction.go,
            onSubmitted: (_) => _submit(),
            decoration: nInput(context),
            style: nInputText(context),
          ),
        ),
        if (_msg.isNotEmpty)
          Semantics(
            liveRegion: true,
            child: Text(context.t(_msg),
                key: const Key('acMsg'), style: text(context, 14, color: _bad ? c.coral : c.muted)),
          ),
        NButton(
          key: const Key('acGo'),
          label: context.t(_busy ? 'acc.busy' : (up ? 'acc.up' : 'acc.in')),
          onPressed: _busy ? null : _submit,
        ),
        if (!up) LinkButton(key: const Key('acForgot'), label: context.t('acc.forgot'), onPressed: _forgot),
      ]),
    );
  }
}

/// Me → Settings (#acPanel, account.js renderAccPanel): the email signed in to the community, Sign out, which
/// forgets the account on this phone (its vault key included) and opens the community's sign-in card, and
/// Delete my account. Put it only while someone is signed in (Community.email).
class AccountPanel extends StatefulWidget {
  const AccountPanel({super.key});

  @override
  State<AccountPanel> createState() => _AccountPanelState();
}

class _AccountPanelState extends State<AccountPanel> {
  var _out = false;

  Future<void> _signOut() async {
    final s = NafasScope.read(context);
    setState(() => _out = true);
    await s.community.signOut(); // the phone forgets the account even when the server can't be told
    s.nav.go('community');
    if (mounted) setState(() => _out = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final who = context.t('acc.as', {'email': context.com.email});
    return Panel(key: const Key('acPanel'), children: [
      PanelHeading(context.t('acc.title'), key: const Key('acTitle')),
      Text(who,
          key: const Key('acWho'), textDirection: autoDir(context, who), style: text(context, 16, color: c.muted)),
      Wrap(spacing: 10, runSpacing: 10, children: [
        NButton(
          key: const Key('acOut'),
          label: context.t('acc.out'),
          kind: ButtonKind.ghost,
          onPressed: _out ? null : _signOut,
        ),
        NButton(
          key: const Key('acDel'),
          label: context.t('del.btn'),
          kind: ButtonKind.danger,
          onPressed: _out ? null : () => showDeleteAccount(context),
        ),
      ]),
    ]);
  }
}

/// Asks for the password, then deletes the community account and everything it shared (Community
/// .deleteAccount); done, the community's sign-in card opens.
Future<void> showDeleteAccount(BuildContext context) async {
  final s = NafasScope.read(context);
  final done = await showNDialog<bool>(context, (context) => const _DeleteAccount());
  if (done == true) s.nav.go('community');
}

class _DeleteAccount extends StatefulWidget {
  const _DeleteAccount();

  @override
  State<_DeleteAccount> createState() => _DeleteAccountState();
}

class _DeleteAccountState extends State<_DeleteAccount> {
  final _pass = TextEditingController();
  var _busy = false, _msg = '', _bad = false;

  @override
  void initState() {
    super.initState();
    _pass.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _pass.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final com = NafasScope.read(context).community;
    setState(() => _busy = true);
    final msg = await com.deleteAccount(_pass.text);
    if (!mounted) return;
    if (msg == null) return Navigator.pop(context, true);
    setState(() {
      _busy = false;
      _msg = msg;
      _bad = true;
    });
  }

  Future<void> _forgot() async {
    final com = NafasScope.read(context).community;
    setState(() => _busy = true);
    final msg = await com.forgot(com.email);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _msg = msg;
      _bad = msg != 'acc.resetSent';
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return NDialog(title: context.t('del.askT'), titleKey: const Key('delAskT'), children: [
      Text(context.t('del.ask'), style: text(context, 16, color: c.muted)),
      NField(
        label: context.t('acc.pass'),
        child: TextField(
          key: const Key('delPass'),
          controller: _pass,
          obscureText: true,
          textDirection: TextDirection.ltr,
          autocorrect: false,
          enableSuggestions: false,
          autofillHints: const [AutofillHints.password],
          inputFormatters: const [Utf16Limit(128)],
          textInputAction: TextInputAction.done,
          decoration: nInput(context),
          style: nInputText(context),
        ),
      ),
      if (_msg.isNotEmpty)
        Semantics(
          liveRegion: true,
          child: Text(context.t(_msg),
              key: const Key('delMsg'), style: text(context, 14, color: _bad ? c.coral : c.muted)),
        ),
      Row(spacing: 10, children: [
        Expanded(
          child: NButton(
            key: const Key('delNo'),
            label: context.t('pf.cancel'),
            kind: ButtonKind.ghost,
            onPressed: () => Navigator.pop(context, false),
          ),
        ),
        Expanded(
          child: NButton(
            key: const Key('delYes'),
            label: context.t(_busy ? 'acc.busy' : 'pf.resetYes'),
            kind: ButtonKind.coral,
            onPressed: _busy || _pass.text.isEmpty ? null : _delete,
          ),
        ),
      ]),
      LinkButton(key: const Key('delForgot'), label: context.t('acc.forgot'), onPressed: _busy ? null : _forgot),
    ]);
  }
}
