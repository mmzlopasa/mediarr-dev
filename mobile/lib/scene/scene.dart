import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../motion.dart';
import '../services/session.dart';
import '../theme.dart';
import 'colors.dart';
import 'look.dart';

export 'colors.dart' show SceneColors;

/// The accent of the screen in view, for what marks the current tab, the upload button and what is
/// on. Screens without a photo get the accent of the settings, the brand's gold unless changed.
class SceneAccent extends InheritedWidget {
  const SceneAccent({super.key, required this.colors, required super.child});

  final SceneColors colors;

  static final _fallbacks = <int, SceneColors>{};

  /// The accent when no photo leads: the one chosen in the settings, lifted by the same rule.
  static SceneColors get fallback => _fallbacks.putIfAbsent(
    Palette.accentDark,
    () => liftAccent(Color(Palette.accentDark)),
  );

  static SceneColors of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SceneAccent>()?.colors ??
      fallback;

  @override
  bool updateShouldNotify(SceneAccent oldWidget) => colors != oldWidget.colors;
}

/// Titles of the scene: screens, months, memories, the account name.
TextStyle sceneSerif(double size, {Color? color, double height = 1}) =>
    TextStyle(
      fontFamily: 'Instrument Serif',
      fontSize: size,
      height: height,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.4,
      color: color ?? Palette.ink,
    );

/// Reads the look of a photo and builds with it; null while it loads, or without a photo.
class SceneLookBuilder extends StatefulWidget {
  const SceneLookBuilder({
    super.key,
    required this.session,
    required this.assetId,
    this.version,
    required this.builder,
  });

  final Session? session;
  final String? assetId;
  final String? version;
  final Widget Function(BuildContext context, SceneLook? look) builder;

  @override
  State<SceneLookBuilder> createState() => _SceneLookBuilderState();
}

class _SceneLookBuilderState extends State<SceneLookBuilder> {
  SceneLook? _look;
  String? _for;

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(SceneLookBuilder old) {
    super.didUpdateWidget(old);
    if (old.assetId != widget.assetId ||
        old.version != widget.version ||
        old.session != widget.session) {
      _read();
    }
  }

  void _read() {
    final session = widget.session;
    final id = widget.assetId;
    _for = id;
    if (session == null || id == null) {
      _look = null;
      return;
    }
    // Shown at once when known; the last look stays until the next is read, for the cross-fade.
    final known = SceneLooks.peek(session, id, version: widget.version);
    if (known != null) {
      _look = known;
      return;
    }
    SceneLooks.of(session, id, version: widget.version).then((look) {
      if (mounted && _for == id && look != null) setState(() => _look = look);
    }, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, widget.assetId == null ? null : _look);
}

/// Behind a screen: its leading photo, blurred, under a veil that keeps text readable. Without a
/// photo, the quiet glow of the brand's colours. Cross-fades when the photo changes; still when the
/// phone asks for less motion.
class SceneBackdrop extends StatelessWidget {
  const SceneBackdrop({super.key, this.look, this.viewer = false});

  final SceneLook? look;

  /// The viewer's backdrop is brighter, with a lighter veil.
  final bool viewer;

  @override
  Widget build(BuildContext context) {
    final light = Palette.light;
    final look = this.look;
    return RepaintBoundary(
      child: AnimatedSwitcher(
        duration: motionOff(context)
            ? Duration.zero
            : const Duration(milliseconds: 600),
        child: look == null
            ? QuietBackdrop(key: ValueKey('quiet $light'), light: light)
            : _Wash(
                key: ValueKey(look),
                look: look,
                light: light,
                viewer: viewer,
              ),
      ),
    );
  }
}

class _Wash extends StatelessWidget {
  const _Wash({
    super.key,
    required this.look,
    required this.light,
    required this.viewer,
  });

  final SceneLook look;
  final bool light;
  final bool viewer;

  @override
  Widget build(BuildContext context) {
    final bright = light ? 1.15 : (viewer ? 0.78 : 0.62);
    final veil = light
        ? const [
            Color(0x8CFAF6F3),
            Color(0xC7FAF6F3),
            Color(0xF0F6F1EE),
            sceneGroundLight,
          ]
        : viewer
        ? const [Color(0x2E0C080A), Color(0x4D0C080A), Color(0x800C080A)]
        : const [
            Color(0x470C080A),
            Color(0x8C0C080A),
            Color(0xDB0C080A),
            sceneGround,
          ];
    final stops = veil.length == 4
        ? const [0.0, 0.38, 0.7, 1.0]
        : const [0.0, 0.5, 1.0];
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: light ? sceneGroundLight : sceneGround),
        Transform.scale(
          scale: 1.15,
          child: ColorFiltered(
            colorFilter: ColorFilter.matrix([
              bright, 0, 0, 0, 0, //
              0, bright, 0, 0, 0, //
              0, 0, bright, 0, 0, //
              0, 0, 0, 1, 0, //
            ]),
            child: RawImage(
              image: look.wash,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: veil,
              stops: stops,
            ),
          ),
        ),
      ],
    );
  }
}

/// The ground of screens no photo leads: soft glows of the logo's colours on near black, or a pale
/// wash of them in the light theme. The glows are a picture made once by
/// `tool/scene/backdrop_test.dart` from [paintSceneGlows]: drawn live, full-screen radial gradients
/// took down the software graphics of an Android emulator as the app started.
class QuietBackdrop extends StatelessWidget {
  const QuietBackdrop({super.key, required this.light});

  final bool light;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ColoredBox(
      color: light ? sceneGroundLight : const Color(0xFF0D0B0C),
      child: Image.asset(
        light ? 'assets/scene/quiet-light.png' : 'assets/scene/quiet-dark.png',
        fit: BoxFit.fill,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        width: double.infinity,
        height: double.infinity,
      ),
    ),
  );
}

// Centre, radii (as parts of the screen) and colour of each glow, as approved.
const _glows = [
  (Offset(0.18, 0.08), Size(0.6, 0.34), Color(0x33FFC83D)),
  (Offset(0.88, 0.14), Size(0.5, 0.3), Color(0x24FF7EB6)),
  (Offset(0.5, 0.46), Size(0.7, 0.4), Color(0x293A55C9)),
  (Offset(0.3, 0.92), Size(0.6, 0.4), Color(0x142EC4A6)),
];

/// Paints the quiet backdrop's glows; only the tool that makes its pictures calls this.
void paintSceneGlows(Canvas canvas, Size size, {required bool light}) {
  canvas.drawRect(
    Offset.zero & size,
    Paint()..color = light ? sceneGroundLight : const Color(0xFF0D0B0C),
  );
  for (final (centre, radii, color) in _glows) {
    final tint = light ? color.withValues(alpha: color.a * 0.7) : color;
    canvas.save();
    canvas.translate(centre.dx * size.width, centre.dy * size.height);
    canvas.scale(radii.width * size.width, radii.height * size.height);
    // A square, not a circle: the gradient is clear well inside it, and a circle of radius 1
    // is drawn with too few sides once scaled up.
    canvas.drawRect(
      Rect.fromCircle(center: Offset.zero, radius: 1),
      Paint()
        ..shader = RadialGradient(
          colors: [tint, tint.withValues(alpha: 0)],
          stops: const [0, 0.7],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1)),
    );
    canvas.restore();
  }
}

/// Whether live blur is affordable: it is not when the phone asks for more contrast, or when frames
/// have been taking too long to draw since the app started (a slow phone).
abstract final class BlurBudget {
  static final slow = ValueNotifier<bool>(false);
  static final _late = ListQueue<bool>();
  static bool _watching = false;

  /// Turns live blur off for tests and for anyone who wants it off.
  static bool disabled = false;

  /// Starts counting slow frames; called once by the app.
  static void watch() {
    if (_watching) return;
    _watching = true;
    SchedulerBinding.instance.addTimingsCallback(_timings);
  }

  /// More than a third of the last 90 frames over 25 ms to draw: blur costs too much here.
  static void _timings(List<ui.FrameTiming> timings) {
    if (slow.value) return;
    for (final timing in timings) {
      _late.addLast(timing.rasterDuration > const Duration(milliseconds: 25));
      if (_late.length > 90) _late.removeFirst();
    }
    if (_late.length >= 90 && _late.where((late) => late).length > 30) {
      slow.value = true;
      SchedulerBinding.instance.removeTimingsCallback(_timings);
    }
  }

  static bool allowed(BuildContext context) =>
      !disabled && !slow.value && !MediaQuery.highContrastOf(context);
}

/// Frosted material: real blur behind it, or an 80 % fill of the same tint where blur is too
/// costly. Only the tab bar uses it over scrolling content.
class FrostedGlass extends StatelessWidget {
  const FrostedGlass({
    super.key,
    required this.radius,
    required this.child,
    this.blur = 26,
  });

  final double radius;
  final double blur;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final light = Palette.light;
    final tint = light ? const Color(0xFFFFFFFF) : const Color(0xFF1E1618);
    final shape = BorderRadius.circular(radius);
    return ValueListenableBuilder<bool>(
      valueListenable: BlurBudget.slow,
      builder: (context, _, _) {
        final live = BlurBudget.allowed(context);
        final body = DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            color: tint.withValues(alpha: live ? 0.62 : 0.8),
          ),
          child: CustomPaint(
            foregroundPainter: LitRim(radius: radius, light: light),
            child: child,
          ),
        );
        return RepaintBoundary(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: shape,
              boxShadow: [
                BoxShadow(
                  color: Color.fromRGBO(0, 0, 0, light ? 0.08 : 0.25),
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
                BoxShadow(
                  color: light
                      ? const Color(0x38502828)
                      : const Color(0x8C000000),
                  blurRadius: 32,
                  spreadRadius: -6,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: shape,
              child: live
                  ? BackdropFilter(
                      filter: ui.ImageFilter.compose(
                        outer: const ColorFilter.matrix(_saturate19),
                        inner: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                      ),
                      child: body,
                    )
                  : body,
            ),
          ),
        );
      },
    );
  }
}

/// Saturation 1.9, the frosted material's lift of the colours behind it.
const List<double> _saturate19 = [
  1.7184, -0.6156, -0.0828, 0, 0, //
  -0.1926, 1.3374, -0.0828, 0, 0, //
  -0.1926, -0.6156, 1.8282, 0, 0, //
  0, 0, 0, 1, 0, //
];

/// The lit edge of glass: bright where the light falls, top left, and at the foot, fading between.
class LitRim extends CustomPainter {
  const LitRim({required this.radius, required this.light});

  final double radius;
  final bool light;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      Radius.circular(radius),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.fromRGBO(255, 255, 255, light ? 0.95 : 0.6),
            const Color.fromRGBO(255, 255, 255, 0.12),
            const Color.fromRGBO(255, 255, 255, 0),
            const Color.fromRGBO(255, 255, 255, 0.06),
            Color.fromRGBO(255, 255, 255, light ? 0.6 : 0.28),
          ],
          stops: const [0, 0.28, 0.52, 0.78, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(LitRim old) => old.radius != radius || old.light != light;
}

/// The quiet fill of glass where there is no live blur: buttons, cards and fields on the backdrop.
Color get glassFill =>
    Palette.light ? const Color(0x8CFFFFFF) : const Color(0x1FFFFFFF);

/// The hairline around glass.
Color get glassEdge =>
    Palette.light ? const Color(0x1F3C1E1E) : const Color(0x2EFFFFFF);

/// A round 44-point button of glass, for the actions at the top of a screen.
class GlassCircle extends StatelessWidget {
  const GlassCircle({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 44,
    this.selected = false,
    this.badge,
  });

  final Widget icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final bool selected;

  /// A count over the corner, when there is one.
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final scene = SceneAccent.of(context);
    final ink = selected ? scene.deep : Palette.ink;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        label: tooltip,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? scene.accent : glassFill,
                  border: Border.all(color: glassEdge, width: 0.5),
                ),
                child: IconTheme.merge(
                  data: IconThemeData(color: ink, size: 21),
                  child: icon,
                ),
              ),
              if (badge != null)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6B7D),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      badge!,
                      style: const TextStyle(
                        fontFamily: 'Inter Tight',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF2A0509),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A large rounded card with a photo, a shade at its foot and a serif title on it.
class PhotoCard extends StatelessWidget {
  const PhotoCard({
    super.key,
    required this.picture,
    required this.title,
    this.subtitle,
    this.radius = 28,
    this.titleSize = 27,
    this.trailing,
    this.onTap,
    this.semanticsLabel,
  });

  final Widget picture;
  final String title;
  final String? subtitle;
  final double radius;
  final double titleSize;
  final Widget? trailing;
  final VoidCallback? onTap;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return Semantics(
      button: onTap != null,
      label: semanticsLabel,
      child: GestureDetector(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            boxShadow: [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, Palette.light ? 0.08 : 0.25),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
              BoxShadow(
                color: Palette.light
                    ? const Color(0x735A2828)
                    : const Color(0xCC000000),
                blurRadius: 40,
                spreadRadius: -18,
                offset: const Offset(0, 24),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: shape,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: Palette.bg3),
                picture,
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xA3000000)],
                      stops: [0.42, 1],
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: shape,
                    border: Border.all(
                      color: const Color(0x2EFFFFFF),
                      width: 0.5,
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 14,
                  bottom: 14,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: sceneSerif(
                                titleSize,
                                color: const Color(0xFFFFF5EF),
                              ),
                            ),
                            if (subtitle != null) ...[
                              const SizedBox(height: 5),
                              Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Inter Tight',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xE0FFF5EF),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      ?trailing,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A heading inside a screen, in the serif, with a link on the right when there is one.
class SceneSectionTitle extends StatelessWidget {
  const SceneSectionTitle(this.title, {super.key, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scene = SceneAccent.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 24, 6, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: sceneSerif(28),
            ),
          ),
          if (action != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                foregroundColor: Palette.light ? Palette.ink : scene.accent,
              ),
              child: Text(
                action!,
                style: const TextStyle(
                  fontFamily: 'Inter Tight',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Rows grouped on a rounded card of glass, as in the account and the settings.
class SceneGroup extends StatelessWidget {
  const SceneGroup({super.key, this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (title != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 20, 32, 8),
          child: Text(
            title!,
            style: TextStyle(
              fontFamily: 'Inter Tight',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Palette.haze,
            ),
          ),
        ),
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Palette.light
              ? const Color(0xB3FFFFFF)
              : const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: glassEdge, width: 0.5),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 54),
                    child: Divider(
                      height: 0.5,
                      thickness: 0.5,
                      color: Palette.light
                          ? const Color(0x1A28181A)
                          : const Color(0x21FFF0E8),
                    ),
                  ),
                children[i],
              ],
            ],
          ),
        ),
      ),
    ],
  );
}

/// One row of a [SceneGroup]: an icon in a small tile, the label and what is set on the right.
class SceneRow extends StatelessWidget {
  const SceneRow({
    super.key,
    required this.icon,
    required this.label,
    this.value,
    this.trailing,
    this.onTap,
    this.danger = false,
    this.chevron = true,
  });

  final IconData icon;
  final String label;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final ink = danger ? Palette.err : Palette.ink;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: danger
                      ? Palette.err.withValues(alpha: 0.12)
                      : (Palette.light
                            ? const Color(0x0F28181A)
                            : const Color(0x1AFFFFFF)),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 17, color: ink),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Inter Tight',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: ink,
                  ),
                ),
              ),
              if (value != null)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.45,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(
                      value!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontFamily: 'Inter Tight',
                        fontSize: 14.5,
                        color: Palette.haze,
                      ),
                    ),
                  ),
                ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              if (chevron && onTap != null && trailing == null) ...[
                const SizedBox(width: 6),
                Icon(Icons.chevron_right, size: 20, color: Palette.dim),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
