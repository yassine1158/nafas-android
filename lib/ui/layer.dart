/// The frame of the full-screen layers, the workout player (#work) and the games (#game): css/move.css
/// .ovl and .ovIn with overlays.css .sosTop, as css/theme.css colours them. Dark blue whatever the
/// app's theme, at most 560 px wide, the head with its × on top, then the layer's parts 14 apart.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'scope.dart';
import 'theme.dart';
import 'widgets.dart';

// The layers' colours.
const layerBg = Color(0xFF0B1D55);
const layerWhite = Color(0xFFFFFFFF);

/// .sosTop p, .wkDone p
const layerSoft = Color(0xFFC3D1F5);

/// .wkTx, .gmCover p, .qFb p, .qEnd p
const layerWords = Color(0xFFD3DEFA);

/// .wkNext, .qTop, .qTime
const layerFaint = Color(0xFF9FB3E4);
const layerMint = Color(0xFF9FE4FF);

/// The layer is dark whatever the app's theme (.ovl color-scheme: dark): its buttons take the dark
/// theme's colours.
final layerTheme = nafasTheme(Brightness.dark);

/// Where the room a layer's parts leave on the screen goes.
enum LayerRoom {
  /// Before the last part, which sits at the bottom (the workout's buttons).
  beforeLast,

  /// Around the last part, which sits in the middle of what is left (margin: auto 0).
  aroundLast,

  /// After everything: the parts stay under the head.
  end,

  /// To the last part, which grows into it (the game's stage, flex: 1).
  fillLast,
}

/// .sosTop: the layer's title and the line under it, the × at the end.
class LayerHead extends StatelessWidget {
  const LayerHead({
    super.key,
    required this.title,
    required this.sub,
    required this.titleKey,
    required this.subKey,
    required this.closeKey,
  });

  final String title, sub;
  final Key titleKey, subKey, closeKey;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 6, children: [
          Semantics(
            header: true,
            child: BalancedText(title,
                key: titleKey,
                textAlign: TextAlign.start,
                wholeWords: true,
                style: display(context, (width * .08).clamp(32, 44), weight: FontWeight.w700, color: layerWhite)),
          ),
          Text(sub, key: subKey, style: text(context, 16, color: layerSoft)),
        ]),
      ),
      CloseRing(key: closeKey, label: context.t('sos.close'), onTap: () => Navigator.maybePop(context)),
    ]);
  }
}

/// .ovl .ovIn: the layer over everything, named [label] for screen readers, under the status bar, with
/// [head] and then [children] 14 apart, scrolling when they do not fit. [room] says where the room
/// left goes. At the bottom the frame keeps clear of the navigation bar, unless [clearBottom] is false
/// because the last part does it itself (the workout's buttons, .wkAct).
class LayerFrame extends StatelessWidget {
  const LayerFrame({
    super.key,
    required this.label,
    required this.head,
    required this.children,
    this.room = LayerRoom.end,
    this.clearBottom = true,
  });

  final String label;
  final Widget head;
  final List<Widget> children;
  final LayerRoom room;
  final bool clearBottom;

  /// How wide the parts are on this screen: the frame's 560 px less its sides.
  static double inner(BuildContext context) {
    final media = MediaQuery.of(context);
    return math.min(media.size.width, 560.0) - _side(media, media.padding.left) - _side(media, media.padding.right);
  }

  /// A side's room: the gutter (5 %, at least 16), or the phone's cut-out when that is more.
  static double _side(MediaQueryData media, double inset) => math.max(math.max(16.0, media.size.width * .05), inset);

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final top = 16 + media.padding.top;
    final bottom = clearBottom ? 20 + media.padding.bottom : 20.0;
    final parts = [head, ...children];
    return Theme(
      data: layerTheme,
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: label,
        child: Material(
          color: layerBg,
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                        _side(media, media.padding.left), top, _side(media, media.padding.right), bottom),
                    child: room == LayerRoom.end
                        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: parts)
                        : FillColumn(
                            minHeight: box.maxHeight - top - bottom,
                            gap: 14,
                            centerLast: room == LayerRoom.aroundLast,
                            growLast: room == LayerRoom.fillLast,
                            children: parts,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
