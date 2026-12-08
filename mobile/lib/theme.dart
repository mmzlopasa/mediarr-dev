import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'scene/scene.dart';

/// The colours of Scene, the app's design: near black grounds warmed by the photo behind them, warm
/// white text, and one accent from the photo that leads the screen (see scene/scene.dart). The light
/// theme is the same, washed toward a pale ground with dark text.
abstract final class Palette {
  /// Set by the app when the theme changes, before anything is drawn with these.
  static bool light = false;

  static Color _pick(int dark, int bright) => Color(light ? bright : dark);

  static Color get bg => _pick(0xFF0C0A0B, 0xFFF4EFEC);
  static Color get bg2 => _pick(0xFF1A1517, 0xFFFBF8F6);
  static Color get bg3 => _pick(0xFF282123, 0xFFE9E1DD);
  static Color get ink => _pick(0xFFFFF5EF, 0xFF1E1517);
  static Color get haze => _pick(0xFFC0B4AF, 0xFF615455);
  static Color get dim => _pick(0xFF978C88, 0xFF74676A);
  static Color get line => _pick(0xFF2A2325, 0xFFE2D9D5);
  static Color get line2 => _pick(0xFF3B3234, 0xFFCFC4BF);

  /// The second colour, for avatars and quiet highlights.
  static Color get violet => _pick(0xFF3A55C9, 0xFF23358F);

  /// What is on or chosen is filled with the accent; [onFill] on it.
  static Color get fill => gold;
  static Color get onFill => onAccent;

  /// The accent for what is on or chosen: the brand's gold unless the person chose another. Screens
  /// led by a photo take theirs from it (SceneAccent).
  static Color get gold => _pick(accentDark, accentLight);

  /// The chosen accent, set by the app with the theme.
  static int accentDark = 0xFFFFD46E;
  static int accentLight = 0xFF8A6500;
  static Color get glassEdge => line;

  /// Surfaces are solid where they hold text over anything; glass is kept for the tab bar.
  static List<Color> get glass => [bg2, bg2];
  static Color get field => _pick(0xFF151112, 0xFFFFFFFF);
  static Color get ok => _pick(0xFF8EF0C8, 0xFF0B8F69);
  static Color get warn => _pick(0xFFFFC98A, 0xFFA85D00);
  static Color get err => _pick(0xFFFF9AA8, 0xFFC62A47);

  /// The button that acts: the brand's gold, lifted, the same in both themes.
  static const buttonGold = Color(0xFFFFD46E);
  static const gold2 = Color(0xFFFFE28F);
  static const gold3 = Color(0xFFE9B84A);
  static const onGold = Color(0xFF2B1B00);

  /// Text on the accent: dark on the pale accent of the dark theme, white on the deep one of the light.
  static Color get onAccent => _pick(0xFF2B1B00, 0xFFFFFFFF);
}

/// Kept as a gradient for the screens that ask for one; it is a single colour.
const goldGradient = LinearGradient(
  colors: [Palette.buttonGold, Palette.buttonGold],
);

/// Titles: screens, months, people, albums, memories, in Instrument Serif. [size] is on the old
/// scale, which ran smaller than the serif's, so it is scaled up to match.
TextStyle displayTitle(double size, {Color? color}) => TextStyle(
  fontFamily: 'Instrument Serif',
  fontSize: size * 1.12,
  height: 1.05,
  fontWeight: FontWeight.w400,
  letterSpacing: -0.4,
  color: color ?? Palette.ink,
);

/// Data from the camera and the file, never words.
TextStyle monoData(double size, {Color? color}) => TextStyle(
  fontFamily: 'JetBrains Mono',
  fontSize: size,
  color: color ?? Palette.ink,
);

TextStyle _text(double size, double weight, Color color) => TextStyle(
  fontFamily: 'Inter Tight',
  fontSize: size,
  color: color,
  fontWeight: FontWeight.values[(weight ~/ 100 - 1).clamp(0, 8)],
  fontVariations: [FontVariation('wght', weight)],
  letterSpacing: -0.1,
);

ThemeData buildTheme({bool light = false}) {
  final was = Palette.light;
  Palette.light = light;
  try {
    return _build(light);
  } finally {
    Palette.light = was;
  }
}

ThemeData _build(bool light) {
  final scheme = (light ? ColorScheme.light : ColorScheme.dark)(
    surface: Palette.bg,
    primary: Palette.gold,
    onPrimary: Palette.onAccent,
    secondary: Palette.violet,
    error: Palette.err,
    onSurface: Palette.ink,
    outline: Palette.line2,
  );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: Palette.line2),
  );
  final pill = RoundedRectangleBorder(borderRadius: BorderRadius.circular(26));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    segmentedButtonTheme: SegmentedButtonThemeData(
      selectedIcon: const SizedBox.shrink(),
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Palette.gold
              : Colors.transparent,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Palette.onAccent
              : Palette.ink,
        ),
        side: WidgetStatePropertyAll(BorderSide(color: Palette.line2)),
      ),
    ),
    dividerTheme: DividerThemeData(color: Palette.line, thickness: 1, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.buttonGold,
        foregroundColor: Palette.onGold,
        minimumSize: const Size(44, 48),
        shape: pill,
        textStyle: _text(15, 650, Palette.onGold),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.ink,
        minimumSize: const Size(44, 48),
        shape: pill,
        side: BorderSide(color: Palette.line2),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: light
          ? const Color(0x8CFFFFFF)
          : const Color(0x1FFFFFFF),
      selectedColor: Palette.gold,
      side: BorderSide(
        color: light ? const Color(0x1F3C1E1E) : const Color(0x2EFFFFFF),
        width: 0.5,
      ),
      shape: const StadiumBorder(),
      labelStyle: _text(13.5, 600, Palette.ink),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? const Color(0xFF34C77B)
            : (light ? const Color(0x2E28181A) : const Color(0x2EFFFFFF)),
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: Palette.gold,
      thumbColor: Palette.gold,
      inactiveTrackColor: Palette.line2,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: Palette.gold),
    popupMenuTheme: PopupMenuThemeData(
      color: Palette.bg2,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    // A list row is one title and one quiet line under it, as on the web.
    listTileTheme: ListTileThemeData(
      subtitleTextStyle: _text(13.5, 400, Palette.haze),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.iOS: _SkyPageTransitions(
          CupertinoPageTransitionsBuilder(),
        ),
        TargetPlatform.android: _SkyPageTransitions(
          PredictiveBackPageTransitionsBuilder(),
        ),
      },
    ),
    fontFamily: 'Inter Tight',
    splashFactory: NoSplash.splashFactory,
    textTheme: TextTheme(
      headlineMedium: displayTitle(30),
      titleLarge: _text(20, 500, Palette.ink),
      titleMedium: _text(16, 600, Palette.ink),
      bodyLarge: _text(15, 400, Palette.ink),
      bodyMedium: _text(14, 400, Palette.haze),
      bodySmall: _text(12.5, 400, Palette.dim),
      labelLarge: _text(14.5, 600, Palette.ink),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: Palette.ink,
      titleTextStyle: displayTitle(25),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.field,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: Palette.gold),
      ),
      labelStyle: _text(14, 500, Palette.haze),
      hintStyle: _text(14, 400, Palette.dim),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Palette.bg2,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Palette.bg3,
      labelTextStyle: WidgetStateProperty.all(_text(12, 500, Palette.haze)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Palette.bg2,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: displayTitle(24),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: Palette.bg2,
      surfaceTintColor: Colors.transparent,
      showDragHandle: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      backgroundColor: Palette.bg3,
      contentTextStyle: TextStyle(
        fontFamily: 'Inter Tight',
        color: Palette.ink,
      ),
    ),
  );
}

/// The page behind everything: the quiet scene, soft glows of the brand's colours on the ground.
/// Screens led by a photo draw their own backdrop over it.
class SkyBackground extends StatelessWidget {
  const SkyBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      QuietBackdrop(light: Palette.light),
      child,
    ],
  );
}

/// Screens are see-through, for the sky behind them. While one slides over another, each brings its
/// own sky, or the two would show through each other.
class _SkyPageTransitions extends PageTransitionsBuilder {
  const _SkyPageTransitions(this.inner);

  final PageTransitionsBuilder inner;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => inner.buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    SkyBackground(child: child),
  );
}

/// A raised surface of the scene: a pale glass over the backdrop, with a hairline edge and one soft
/// shadow where it floats. No live blur: these sit in lists.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.radius = 24,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.solid = false,
  });

  final Widget child;
  final double radius;
  final EdgeInsets padding;
  final EdgeInsets margin;

  /// Opaque, for a card that floats over anything, such as a sheet.
  final bool solid;

  @override
  Widget build(BuildContext context) => Container(
    margin: margin,
    padding: padding,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: glassEdge, width: 0.5),
      color: solid
          ? Palette.bg2
          : (Palette.light ? const Color(0xB3FFFFFF) : const Color(0x17FFFFFF)),
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

/// The design's round icon. When it is on, it takes the accent.
class RingIcon extends StatelessWidget {
  const RingIcon(this.icon, {super.key, this.on = false, this.size = 38});

  final IconData icon;
  final bool on;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: glassFill,
      border: Border.all(color: glassEdge, width: 0.5),
    ),
    child: Container(
      decoration: const BoxDecoration(shape: BoxShape.circle),
      child: Icon(
        icon,
        size: size * 0.5,
        color: on ? Palette.gold : Palette.ink,
      ),
    ),
  );
}

/// The accent call-to-action button of the design system.
class GoldButton extends StatelessWidget {
  const GoldButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Palette.buttonGold,
          borderRadius: BorderRadius.circular(28),
          boxShadow: const [
            BoxShadow(
              color: Color(0x4D000000),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: enabled ? onPressed : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy)
                    const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Palette.onGold,
                      ),
                    )
                  else if (icon != null)
                    Icon(icon, size: 18, color: Palette.onGold),
                  if (busy || icon != null) const SizedBox(width: 8),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(color: Palette.onGold),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown instead of invented content when there is nothing to show.
class EmptyMessage extends StatelessWidget {
  const EmptyMessage({
    super.key,
    required this.icon,
    required this.text,
    this.action,
  });

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: Palette.dim),
          const SizedBox(height: 14),
          Text(
            text,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    ),
  );
}

/// A grey line where text will be, while it loads. Never a made-up value.
class SkeletonLine extends StatelessWidget {
  const SkeletonLine({super.key, this.widthFactor = 1, this.height = 12});

  final double widthFactor;
  final double height;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    alignment: Alignment.centerLeft,
    widthFactor: widthFactor,
    child: Container(
      height: height,
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: Palette.light
            ? const Color(0x1428181A)
            : const Color(0x1AFFFFFF),
        borderRadius: BorderRadius.circular(6),
      ),
    ),
  );
}
