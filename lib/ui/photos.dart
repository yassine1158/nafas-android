/// The face photos (js/features/photos.js): taking one with the camera or from the phone's photos, the
/// photos page (then and now, the strip), Today's reminder and onboarding's selfie. They stay on this
/// phone (PhotoStore).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import '../data/photo_store.dart';
import 'icons.dart';
import 'pickers.dart';
import 'scope.dart';
import 'sub_page.dart';
import 'theme.dart';
import 'toast.dart';
import 'widgets.dart';

/// Asks the phone for a face photo from [source]: null when none was taken. At most 720 px on its longer
/// side and JPEG at 82 %, as the web app's shrink() kept them. Tests put their own here.
@visibleForTesting
Future<Uint8List?> Function(ImageSource source) pickFacePhoto = _pickFacePhoto;

Future<Uint8List?> _pickFacePhoto(ImageSource source) async {
  final f = await ImagePicker().pickImage(
      source: source, maxWidth: 720, maxHeight: 720, imageQuality: 82, preferredCameraDevice: CameraDevice.front);
  return f?.readAsBytes();
}

/// A photo's type from its first bytes; JPEG when it is none of the others.
String photoType(Uint8List b) {
  bool has(String sig, [int at = 0]) {
    if (b.length < at + sig.length) return false;
    for (var i = 0; i < sig.length; i++) {
      if (b[at + i] != sig.codeUnitAt(i)) return false;
    }
    return true;
  }

  if (has('\x89PNG')) return 'image/png';
  if (has('RIFF') && has('WEBP', 8)) return 'image/webp';
  if (has('GIF8')) return 'image/gif';
  return 'image/jpeg';
}

/// Whether it is time for a face photo: there is none, or the last is a week old (renderPhotos' due).
bool photoDue(PhotoStore photos, int now) {
  final all = photos.all();
  return all.isEmpty || now - all.last.at >= 7 * kDay;
}

/// Takes a face photo: the camera or the phone's photos, then keeps it ("Saved"), or says it could not.
Future<void> takeFacePhoto(BuildContext context) async {
  final source = await showNDialog<ImageSource>(
    context,
    (context) => NDialog(title: context.t('photo.section'), children: [
      NButton(
        key: const Key('srcCamera'),
        label: context.t('photo.take'),
        onPressed: () => Navigator.pop(context, ImageSource.camera),
      ),
      NButton(
        key: const Key('srcGallery'),
        label: context.t('photo.gallery'),
        kind: ButtonKind.ghost,
        onPressed: () => Navigator.pop(context, ImageSource.gallery),
      ),
    ]),
  );
  if (source == null || !context.mounted) return;
  final scope = NafasScope.read(context);
  String t(String key) => scope.i18n.t(scope.store.lang, key);
  try {
    final bytes = await pickFacePhoto(source);
    if (bytes == null || bytes.isEmpty) return;
    await scope.photos.put(PhotoRec(id: uid(), at: scope.store.now(), type: photoType(bytes)), bytes);
    if (context.mounted) showToast(context, t('toast.saved'));
  } on Exception {
    if (context.mounted) showToast(context, t('photo.fail'));
  }
}

/// A photo's name: "Day n", counted from the quit day (day 1 at least), or its date when there is no profile.
String shotLabel(BuildContext context, PhotoRec p) {
  final profile = NafasScope.of(context).store.profile;
  if (profile == null) return context.fmtDate(p.at);
  return context.t('photo.day', {'n': math.max(1, ((p.at - profile.quitAt) / kDay).floor() + 1)});
}

/// The ghost button that takes a face photo, at the start of its line.
Widget _takeButton(BuildContext context, String id, {String label = 'photo.take'}) => Align(
      alignment: AlignmentDirectional.centerStart,
      child: NButton(
          key: Key(id), label: context.t(label), kind: ButtonKind.ghost, onPressed: () => takeFacePhoto(context)),
    );

/// A photo whose file cannot be read shows the soft background under it.
Widget _none(BuildContext context, Object error, StackTrace? stack) => const SizedBox.shrink();

/// The round picture (.ph): [rec]'s photo filling the circle from its top (where a selfie's face is: the web
/// app shows the same part), or the drawn face.
class FacePhoto extends StatelessWidget {
  const FacePhoto({super.key, required this.rec});

  final PhotoRec? rec;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final r = rec;
    return ClipOval(
      child: SizedBox.square(
        dimension: 84,
        child: ColoredBox(
          color: c.soft,
          child: r == null
              ? Center(child: Svg(Glyph.face, size: 44, color: c.teal))
              : Image.file(NafasScope.read(context).photos.file(r.id),
                  fit: BoxFit.cover, alignment: Alignment.topCenter, excludeFromSemantics: true, errorBuilder: _none),
        ),
      ),
    );
  }
}

/// Today's "Your face" panel (#photoRem), when [photoDue]: the last photo, a word and Take a photo.
class PhotoReminder extends StatelessWidget {
  const PhotoReminder({super.key});

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final last = NafasScope.of(context).photos.all().lastOrNull;
    return Panel(key: const Key('photoRem'), children: [
      Row(spacing: 14, children: [
        FacePhoto(key: const Key('remPh'), rec: last),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
            Text(context.t('photo.section'),
                key: const Key('remLbl'), style: text(context, 14, weight: FontWeight.w600, color: c.muted)),
            Text(context.t(last == null ? 'photo.empty' : 'photo.remind'),
                key: const Key('remText'), style: text(context, 16, color: c.ink)),
          ]),
        ),
      ]),
      _takeButton(context, 'remTake'),
    ]);
  }
}

/// Onboarding's last step starts with the selfie (.panel.selfie): the newest photo or the face, then
/// "A photo of you, today", why, and Take a photo (Take another once there is one).
class SelfiePanel extends StatelessWidget {
  const SelfiePanel({super.key});

  @override
  Widget build(BuildContext context) {
    final photos = NafasScope.of(context).photos;
    return ListenableBuilder(
      listenable: photos,
      builder: (context, _) {
        final c = NafasColors.of(context);
        final last = photos.all().lastOrNull;
        return Panel(key: const Key('selfie'), children: [
          Row(spacing: 14, children: [
            FacePhoto(key: const Key('selfiePrev'), rec: last),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
                Semantics(
                  header: true,
                  child: BalancedText(context.t('ob.photo.title'),
                      key: const Key('selfieT'),
                      textAlign: TextAlign.start,
                      shrinkWrap: true,
                      style: display(context, 19, color: c.ink)),
                ),
                Text(context.t('ob.photo.sub'), key: const Key('selfieSub'), style: text(context, 16, color: c.muted)),
                NButton(
                  key: const Key('selfieBtn'),
                  label: context.t(last == null ? 'photo.take' : 'photo.retake'),
                  kind: ButtonKind.ghost,
                  onPressed: () => takeFacePhoto(context),
                ),
              ]),
            ),
          ]),
        ]);
      },
    );
  }
}

/// The photos page (#photoPanel): Take a photo, the note, then and now (the first photo against the
/// last, once there are two), and every photo, newest first.
class PhotosPage extends StatelessWidget {
  const PhotosPage({super.key});

  @override
  Widget build(BuildContext context) {
    final photos = NafasScope.of(context).photos;
    return NafasPage(id: 'photos', children: [
      Padding(
        padding: const EdgeInsets.only(top: 20),
        child: ListenableBuilder(
          listenable: photos,
          builder: (context, _) {
            final c = NafasColors.of(context);
            final shots = photos.all();
            return Panel(key: const Key('photoPanel'), children: [
              _takeButton(context, 'photoTake'),
              Text(context.t('photo.hint'), key: const Key('photoNote'), style: text(context, 14, color: c.muted)),
              if (shots.length > 1)
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: _Compare(
                      key: const Key('cmp'),
                      first: shots.first,
                      last: shots.last,
                      firstLabel: shotLabel(context, shots.first),
                      lastLabel: shotLabel(context, shots.last),
                    ),
                  ),
                ),
              if (shots.isEmpty)
                Text(context.t('photo.empty'), key: const Key('photoEmpty'), style: text(context, 16, color: c.muted)),
              _Strip(shots: shots.reversed.toList()),
            ]);
          },
        ),
      ),
    ]);
  }
}

/// Then and now (.cmp): the first photo, the last one over it from the line on, and the line moved by a
/// drag or a tap (an input type=range: also with the arrow keys or a screen reader, 5 % a step). Left to
/// right in every language, as on the web.
class _Compare extends StatefulWidget {
  const _Compare(
      {super.key, required this.first, required this.last, required this.firstLabel, required this.lastLabel});

  final PhotoRec first, last;
  final String firstLabel, lastLabel;

  @override
  State<_Compare> createState() => _CompareState();
}

class _CompareState extends State<_Compare> {
  final _focus = FocusNode();

  /// Where the line is, from 0 (left) to 1 (right).
  double _x = .5;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _set(double x) => setState(() => _x = x.clamp(0, 1));

  /// One step of 5 % to the right (1) or the left (-1), from the nearest whole percent.
  void _step(int dir) => _set(((_x * 100).round() + 5 * dir) / 100);

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final dir = switch (e.logicalKey) {
      LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.arrowUp => 1,
      LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowDown => -1,
      _ => 0,
    };
    if (dir == 0) return KeyEventResult.ignored;
    _step(dir);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final photos = NafasScope.read(context).photos;
    // The tags' words in the page's script (Arabic lines are taller), laid out left to right like the box.
    final tag = display(context, 13,
        color: Colors.white,
        tracking: 0,
        height: displayNormal(13),
        rtlHeight: displayNormalArabic(13));
    final pct = (_x * 100).round();
    String shown(int p) => '${p.clamp(0, 100)}%';
    return Semantics(
      container: true,
      slider: true,
      label: context.t('photo.compare'),
      value: shown(pct),
      increasedValue: shown(pct + 5),
      decreasedValue: shown(pct - 5),
      onIncrease: () => _step(1),
      onDecrease: () => _step(-1),
      child: Focus(
        focusNode: _focus,
        onKeyEvent: _key,
        child: FocusRing(
          focus: _focus,
          radius: 18,
          child: AspectRatio(
            aspectRatio: 3 / 4,
            child: ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(18)),
              child: ColoredBox(
                color: NafasColors.of(context).soft,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: LayoutBuilder(builder: (context, box) {
                    final w = box.maxWidth, h = box.maxHeight, at = w * _x;
                    void move(Offset p) => _set(p.dx / w);
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (d) => move(d.localPosition),
                      onHorizontalDragStart: (d) => move(d.localPosition),
                      onHorizontalDragUpdate: (d) => move(d.localPosition),
                      child: ExcludeSemantics(
                        child: Stack(fit: StackFit.expand, children: [
                          Image.file(photos.file(widget.first.id),
                              key: const Key('cmpA'), fit: BoxFit.cover, errorBuilder: _none),
                          ClipRect(
                            clipper: _FromX(at),
                            child: Image.file(photos.file(widget.last.id),
                                key: const Key('cmpB'), fit: BoxFit.cover, errorBuilder: _none),
                          ),
                          Positioned(
                            key: const Key('cmpDv'),
                            left: at - 1.5,
                            top: 0,
                            width: 3,
                            height: h,
                            child: const DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                boxShadow: [BoxShadow(color: Color(0x73000000), blurRadius: 10)],
                              ),
                            ),
                          ),
                          Positioned(
                            left: at - 17,
                            top: h / 2 - 17,
                            width: 34,
                            height: 34,
                            child: const DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [BoxShadow(color: Color(0x4D000000), offset: Offset(0, 2), blurRadius: 8)],
                              ),
                            ),
                          ),
                          Positioned(left: 10, bottom: 10, child: _Tag(widget.firstLabel, style: tag, id: 'cmpAL')),
                          Positioned(right: 10, bottom: 10, child: _Tag(widget.lastLabel, style: tag, id: 'cmpBL')),
                        ]),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps what is right of [x].
class _FromX extends CustomClipper<Rect> {
  const _FromX(this.x);

  final double x;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(x.clamp(0, size.width), 0, size.width, size.height);

  @override
  bool shouldReclip(_FromX old) => old.x != x;
}

/// The dark see-through pill of the tags and the delete buttons over photos.
const _overPhoto = Color(0xB8061440);

/// A photo's name over then and now (.tag).
class _Tag extends StatelessWidget {
  const _Tag(this.label, {required this.style, required this.id});

  final String label;
  final TextStyle style;
  final String id;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        key: Key(id),
        decoration: const BoxDecoration(color: _overPhoto, borderRadius: BorderRadius.all(Radius.circular(999))),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(label, style: style),
        ),
      );
}

/// Every photo, newest first, in a row that scrolls sideways (.strip): each with its name and a delete
/// button. Only those in view are built.
class _Strip extends StatelessWidget {
  const _Strip({required this.shots});

  final List<PhotoRec> shots;

  /// Takes the photo out at once (and its file); the toast's Undo puts it back as it was.
  static void _delete(BuildContext context, PhotoRec rec) {
    final scope = NafasScope.read(context);
    String t(String key) => scope.i18n.t(scope.store.lang, key);
    final photos = scope.photos;
    final gone = photos.delete(rec.id).then<Uint8List?>((b) => b, onError: (Object _) => null);
    Future<void> undo() async {
      final bytes = await gone;
      if (bytes == null) return;
      try {
        await photos.put(rec, bytes);
      } on Exception {
        // It stays deleted.
      }
    }

    showToast(context, t('toast.deleted'), action: (label: t('toast.undo'), onTap: () => unawaited(undo())));
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final caption = text(context, 13, color: c.muted);
    final labels = [for (final s in shots) shotLabel(context, s)];
    // As tall as the tallest name under its photo.
    var under = 0.0;
    for (final l in labels) {
      final p = TextPainter(
        text: TextSpan(text: l, style: caption),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: 96);
      under = math.max(under, p.height);
      p.dispose();
    }
    return SizedBox(
      key: const Key('strip'),
      // The web's strip keeps 4 px under it, also when it is empty.
      height: shots.isEmpty ? 4 : 128 + 4 + under + 4,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(bottom: 4),
        itemCount: shots.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final s = shots[i];
          return SizedBox(
            key: Key('shot-${s.id}'),
            width: 96,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 4, children: [
              Stack(children: [
                ClipRRect(
                  key: Key('shotI-${s.id}'),
                  borderRadius: const BorderRadius.all(Radius.circular(12)),
                  child: SizedBox(
                    width: 96,
                    height: 128,
                    child: ColoredBox(
                      color: c.soft,
                      child: Image.file(NafasScope.read(context).photos.file(s.id),
                          fit: BoxFit.cover, semanticLabel: labels[i], errorBuilder: _none),
                    ),
                  ),
                ),
                PositionedDirectional(
                  top: 4,
                  end: 4,
                  child: Pressable(
                    key: Key('delPhoto-${s.id}'),
                    onTap: () => _delete(context, s),
                    radius: const BorderRadius.all(Radius.circular(20)),
                    child: Semantics(
                      label: context.t('prog.delete'),
                      child: const DecoratedBox(
                        decoration: BoxDecoration(color: _overPhoto, shape: BoxShape.circle),
                        child: SizedBox.square(
                            dimension: 40, child: Center(child: Svg(Glyph.bin, size: 20, color: Colors.white))),
                      ),
                    ),
                  ),
                ),
              ]),
              ExcludeSemantics(
                child: Text(labels[i], key: Key('shotL-${s.id}'), textAlign: TextAlign.center, style: caption),
              ),
            ]),
          );
        },
      ),
    );
  }
}
