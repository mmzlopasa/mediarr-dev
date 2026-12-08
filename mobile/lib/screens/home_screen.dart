import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediarr_api/api.dart';

import '../services/app_lock.dart';
import '../services/backup.dart';
import '../services/devices.dart';
import '../services/session.dart';
import '../services/settings.dart';
import '../services/shared_files.dart';
import '../services/uploads.dart';
import '../motion.dart';
import '../scene/lead.dart';
import '../scene/scene.dart';
import '../theme.dart';
import 'server_status.dart';
import 'albums_screen.dart';
import 'timeline_screen.dart';
import 'app_header.dart';
import 'library_screen.dart';
import 'people_screens.dart';
import '../l10n/l10n.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      unawaited(_reportDevice());
      // Notices and the phone's questions wait until the app lock has been passed.
      await ref.read(appLockProvider.notifier).whenUnlocked();
      final session = ref.read(sessionProvider).value;
      if (mounted && session != null) {
        unawaited(showUpdateNoticeIfNew(context, session));
        unawaited(ref.read(backupProvider).askLocationIfWaiting());
      }
    });
    SharedFilesChannel.listen((files) async {
      // Files shared from another app are only taken in once the app lock has been passed.
      if (!mounted) return;
      await ref.read(appLockProvider.notifier).whenUnlocked();
      if (!mounted) return;
      ref.read(uploadsProvider.notifier).addShared(files);
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const UploadPage()));
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_recheckServer());
      unawaited(_mirrorAlbums());
      unawaited(_reportDevice());
    }
  }

  /// The server counts what is safe from this phone, from the checksums it is given here.
  Future<void> _reportDevice() async {
    final session = ref.read(sessionProvider).value;
    if (session == null) return;
    try {
      await reportThisDevice(session.api, ref.read(backupProvider));
    } on ApiException {
      // Next time; the native engine still reports how it is doing.
    } on MissingPluginException {
      // No native backup on this platform.
    } on PlatformException {
      // The same.
    }
  }

  Future<void> _mirrorAlbums() async {
    final settings = ref.read(settingsProvider);
    final session = ref.read(sessionProvider).value;
    if (!settings.mirrorAlbums || settings.readOnly || session == null) return;
    try {
      final phone = await ref.read(backupProvider).albumChecksums();
      await mirrorAlbums(session.api, phone);
    } on ApiException {
      // Next time: nothing is lost, as only the album membership waits.
    } on MissingPluginException {
      // No native backup on this platform.
    } on PlatformException {
      // The same.
    }
  }

  Future<void> _recheckServer() async {
    final moved = await ref.read(sessionProvider.notifier).recheckServer();
    if (moved == null) return;
    try {
      await ref.read(backupProvider).setServer(moved);
    } on MissingPluginException {
      // No native backup on this platform.
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider).value;
    final lead = ref.watch(sceneLeadProvider)[SceneSlot.values[_tab]];
    // Built once here, so a new accent redraws the backdrop and the bar, never the screens.
    final pages = IndexedStack(
      index: _tab,
      children: const [
        TimelineScreen(),
        SearchScreen(),
        AlbumsScreen(),
        LibraryScreen(),
      ],
    );
    final bar = _FloatingNav(
      selected: _tab,
      onSelected: (value) => setState(() => _tab = value),
    );
    return SceneLookBuilder(
      session: session,
      assetId: lead,
      builder: (context, look) => SceneAccent(
        colors: look?.colors ?? SceneAccent.fallback,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            fit: StackFit.expand,
            children: [
              SceneBackdrop(look: look),
              pages,
              // The foot of the screen darkens a little under the bar, so the bar reads over photos.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 120,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Palette.bg.withValues(alpha: 0),
                          Palette.bg.withValues(
                            alpha: Palette.light ? 0.6 : 0.5,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          extendBody: true,
          bottomNavigationBar: bar,
        ),
      ),
    );
  }
}

/// The floating bar: a capsule of frosted glass with the places you go every day, the one you are
/// in held in a lens tinted with the screen's colour, and apart from it the round + in that colour,
/// which adds photos and videos (with how many are still going).
class _FloatingNav extends ConsumerWidget {
  const _FloatingNav({required this.selected, required this.onSelected});

  static List<(IconData, IconData, String)> get _items => [
    (Icons.photo_outlined, Icons.photo, l.homeScreenMedia),
    (Icons.search, Icons.search, l.homeScreenSearch),
    (Icons.photo_album_outlined, Icons.photo_album, l.homeScreenAlbums),
    (Icons.grid_view_outlined, Icons.grid_view_rounded, l.homeScreenLibrary),
  ];

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readOnly = ref.watch(settingsProvider).readOnly;
    final working = ref
        .watch(uploadsProvider)
        .where((task) => !task.finished)
        .length;
    final scene = SceneAccent.of(context);
    final light = Palette.light;
    final on = light ? scene.deep : scene.accent;
    final off = light ? const Color(0xBD28181A) : const Color(0xCCFFF5EF);
    final quick = motionOff(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    // The labels grow with the phone's text size, but only so far: the bar keeps its shape.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, 0, 14, math.max(bottom - 10, 14)),
        child: Row(
          children: [
            Expanded(
              child: FrostedGlass(
                radius: 31,
                child: SizedBox(
                  height: 62,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Row(
                      children: [
                        for (var i = 0; i < _items.length; i++)
                          Expanded(
                            child: Semantics(
                              button: true,
                              selected: i == selected,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => onSelected(i),
                                child: AnimatedContainer(
                                  duration: quick,
                                  curve: Curves.easeOutCubic,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(26),
                                    color: i == selected
                                        ? scene.accent.withValues(
                                            alpha: light ? 0.45 : 0.16,
                                          )
                                        : scene.accent.withValues(alpha: 0),
                                    border: Border.all(
                                      width: 0.5,
                                      color: i == selected
                                          ? scene.accent.withValues(alpha: 0.35)
                                          : Colors.transparent,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        i == selected
                                            ? _items[i].$2
                                            : _items[i].$1,
                                        size: 23,
                                        color: i == selected ? on : off,
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        _items[i].$3,
                                        maxLines: 1,
                                        overflow: TextOverflow.fade,
                                        softWrap: false,
                                        style: TextStyle(
                                          fontFamily: 'Inter Tight',
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: i == selected ? on : off,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (!readOnly) ...[
              const SizedBox(width: 13),
              Tooltip(
                message: l.homeScreenAdd,
                child: Semantics(
                  button: true,
                  label: working > 0
                      ? l.homeScreenAddUploading('$working')
                      : l.homeScreenAdd,
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const UploadPage(),
                      ),
                    ),
                    child: AnimatedContainer(
                      duration: quick,
                      width: 62,
                      height: 62,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scene.accent,
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color.lerp(scene.accent, Colors.white, 0.18)!,
                            scene.accent,
                          ],
                        ),
                        boxShadow: [
                          const BoxShadow(
                            color: Color(0x4D000000),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                          BoxShadow(
                            color: scene.accent.withValues(alpha: 0.4),
                            blurRadius: 28,
                            spreadRadius: -6,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: working > 0
                          ? Text(
                              '$working',
                              style: TextStyle(
                                fontFamily: 'Inter Tight',
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: scene.deep,
                              ),
                            )
                          : Icon(Icons.add, size: 28, color: scene.deep),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
