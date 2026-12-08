import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../brand.dart';
import '../l10n/l10n.dart';
import '../services/app_lock.dart';
import '../scene/scene.dart';
import '../theme.dart';

/// Sits above the app's navigator. While the app is locked, or on its way to the background with
/// the lock on, the app is not painted at all: only the logo is, so neither someone holding the
/// phone nor the list of recent apps sees a photo. What runs keeps running behind it.
class LockGate extends ConsumerStatefulWidget {
  const LockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      ref.read(appLockProvider.notifier).lifecycleChanged(state);

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);
    final hidden = lock.hidesApp;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Offstage paints nothing and takes no taps, but keeps every screen as it was.
        Offstage(offstage: hidden, child: widget.child),
        if (hidden) LockScreen(canUnlock: lock.ready && lock.locked),
      ],
    );
  }
}

/// The logo on the quiet scene, a line that says what is going on, and the button that asks for
/// the phone's lock, in the brand's gold.
class LockScreen extends ConsumerWidget {
  const LockScreen({super.key, required this.canUnlock});

  /// Shown only while locked: the cover on the way to the background has nothing to unlock.
  final bool canUnlock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gold = SceneColors.gold;
    return Material(
      color: Palette.bg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          QuietBackdrop(light: Palette.light),
          SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 5),
                const BrandMark(size: 104),
                const SizedBox(height: 26),
                const BrandLogo(size: 38, mark: false),
                const SizedBox(height: 26),
                // Said only while there is something to unlock; the cover is the logo alone.
                ExcludeSemantics(
                  excluding: !canUnlock,
                  child: Opacity(
                    opacity: canUnlock ? 1 : 0,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 48),
                      child: Text(
                        l.appLockLockedHint,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Inter Tight',
                          fontSize: 15,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                          color: Palette.haze,
                        ),
                      ),
                    ),
                  ),
                ),
                const Spacer(flex: 6),
                // Keeps its place, so the logo does not move when the button comes.
                Visibility(
                  visible: canUnlock,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: Column(
                    children: [
                      Semantics(
                        button: true,
                        label: l.appLockUnlock,
                        excludeSemantics: true,
                        child: GestureDetector(
                          onTap: canUnlock
                              ? () =>
                                    ref.read(appLockProvider.notifier).unlock()
                              : null,
                          child: Container(
                            height: 56,
                            padding: const EdgeInsets.fromLTRB(22, 0, 28, 0),
                            decoration: BoxDecoration(
                              color: gold.accent,
                              borderRadius: BorderRadius.circular(28),
                              boxShadow: [
                                const BoxShadow(
                                  color: Color(0x4D000000),
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                                BoxShadow(
                                  color: gold.accent.withValues(alpha: 0.35),
                                  blurRadius: 30,
                                  spreadRadius: -8,
                                  offset: const Offset(0, 14),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.lock_open,
                                  size: 24,
                                  color: gold.deep,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  l.appLockUnlock,
                                  style: TextStyle(
                                    fontFamily: 'Inter Tight',
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: gold.deep,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 72),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
