import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:mediarr_api/api.dart';

import '../services/session.dart';
import '../services/trash.dart';
import '../services/timeline.dart';
import '../services/uploads.dart';
import '../scene/lead.dart';
import '../scene/scene.dart';
import '../theme.dart';
import 'fix_sheet.dart';
import 'share_sheet.dart';
import '../services/settings.dart';
import '../timeline/layout.dart';
import 'app_header.dart';
import 'stories_strip.dart';
import 'album_sheets.dart';
import 'asset_picture.dart';
import 'organize_screens.dart';
import 'viewer_screen.dart';
import 'waiting_strip.dart';
import '../l10n/l10n.dart';
import 'cull_screen.dart';

class TimelineScreen extends ConsumerStatefulWidget {
  const TimelineScreen({super.key});

  @override
  ConsumerState<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends ConsumerState<TimelineScreen> {
  static const _pollEvery = Duration(seconds: 5);
  final _selected = <String>{};
  Timer? _poll;
  AccountStats? _stats;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _store.refresh();
      _loadStats();
    });
    // New photos appear while uploads and server processing are going on.
    _poll = Timer.periodic(_pollEvery, (_) => _store.refresh());
  }

  /// The count under the title, from the server.
  Future<void> _loadStats() async {
    final session = ref.read(sessionProvider).value;
    if (session == null) return;
    try {
      final stats = await session.api.getMyStats();
      if (mounted && stats != null) setState(() => _stats = stats);
    } on ApiException {
      // The line stays a skeleton until the server answers.
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  TimelineStore get _store => ref.read(timelineProvider);

  void _toggle(String id) {
    final settings = ref.read(settingsProvider);
    if (settings.readOnly) return;
    if (settings.haptics) HapticFeedback.selectionClick();
    _toggleNow(id);
  }

  void _toggleNow(String id) => setState(() {
    if (!_selected.remove(id)) _selected.add(id);
  });

  Future<void> _act(BulkRequestActionEnum action) async {
    final ids = _selected.toList();
    try {
      await _store.act(ids, action);
      if (mounted) setState(_selected.clear);
    } on ApiException catch (cause) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l.timelineScreenActionFailed(cause.message ?? '')),
          ),
        );
      }
    }
  }

  Future<void> _cullDay(List<TimelineItem> items, Session session) async {
    await openCull(context, session, items);
    if (mounted) await _store.refresh(reloadLoaded: true);
  }

  Future<void> _more(String choice, Session session) async {
    switch (choice) {
      case 'save':
        await saveAssetsToPhone(context, session, _selected.toList());
      case 'archive':
        await _act(BulkRequestActionEnum.archive);
      case 'tag':
        final done = await showAddTag(context, session, _selected.toList());
        if (done && mounted) setState(_selected.clear);
      case 'dates' || 'locations':
        final done = await showFixSheet(
          context,
          session,
          _selected.toList(),
          dates: choice == 'dates',
        );
        if (done && mounted) {
          setState(_selected.clear);
          await _store.refresh(reloadLoaded: true);
        }
      case 'cull':
        final chosen = {..._selected};
        await openCull(context, session, [
          for (final item in _store.loadedItems)
            if (chosen.contains(item.id)) item,
        ]);
        if (mounted) {
          setState(_selected.clear);
          await _store.refresh(reloadLoaded: true);
        }
      case 'vault':
        final status = await session.api.getVaultStatus();
        if (!mounted) return;
        if (status?.hasPin != true) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(l.timelineScreenSetVaultPin)));
          return;
        }
        await _act(BulkRequestActionEnum.vault);
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.timelineScreenDeleteTitle('${_selected.length}')),
        content: TrashSentence(
          (days) => days == null
              ? l.timelineScreenTrashRestorable
              : l.timelineScreenTrashDays(days),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l.timelineScreenCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              l.timelineScreenDelete,
              style: TextStyle(color: Palette.err),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) await _act(BulkRequestActionEnum.delete);
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(timelineProvider);
    final session = ref.watch(sessionProvider).value;
    ref.listen(uploadsProvider, (previous, next) {
      final before = previous?.where((task) => task.finished).length ?? 0;
      if (next.where((task) => task.finished).length > before) store.refresh();
    });
    final text = Theme.of(context).textTheme;
    final months = store.months;

    if (session == null) return const SizedBox.shrink();
    // The newest photo leads the library: its colours are the screen's.
    String? lead;
    for (final month in months ?? const <TimelineMonth>[]) {
      final items = month.items;
      if (items != null && items.isNotEmpty) {
        lead = items.first.id;
        break;
      }
    }
    leadScene(context, ref, SceneSlot.media, lead);
    final stats = _stats;

    Widget body;
    if (months == null) {
      body = store.failed
          ? EmptyMessage(
              icon: Icons.cloud_off,
              text: l.timelineScreenLoadFailed,
              action: GoldButton(
                label: l.timelineScreenTryAgain,
                onPressed: store.refresh,
              ),
            )
          : Center(child: CircularProgressIndicator(color: Palette.gold));
    } else if (months.isEmpty) {
      body = EmptyMessage(
        icon: Icons.photo_outlined,
        text: l.timelineScreenEmpty,
      );
    } else {
      body = TimelineGrid(
        onRefresh: _loadStats,
        header: StoriesStrip(session: session),
        store: store,
        session: session,
        selected: _selected,
        onCull: (items) => _cullDay(items, session),
        onToggle: _toggle,
        onOpen: (index) => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ViewerScreen(initialIndex: index),
          ),
        ),
      );
    }

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.zero,
            child: Row(
              children: [
                if (_selected.isEmpty) ...[
                  Expanded(
                    child: AppHeader(
                      title: l.timelineScreenMedia,
                      subtitle: stats == null
                          ? const SizedBox(width: 150, child: SkeletonLine())
                          : Text(
                              l.accountSheetPhotosAndVideos(
                                NumberFormat.decimalPattern(
                                  Localizations.localeOf(context).toString(),
                                ).format(stats.photos + stats.videos),
                              ),
                            ),
                    ),
                  ),
                ] else ...[
                  IconButton(
                    tooltip: l.timelineScreenClearSelection,
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(_selected.clear),
                  ),
                  Text('${_selected.length}', style: text.titleLarge),
                  const Spacer(),
                  IconButton(
                    tooltip: l.timelineScreenAddToAlbum,
                    icon: const Icon(Icons.photo_album_outlined),
                    onPressed: () async {
                      final added = await showAddToAlbum(
                        context,
                        session,
                        _selected.toList(),
                      );
                      if (added && mounted) setState(_selected.clear);
                    },
                  ),
                  IconButton(
                    tooltip: l.timelineScreenShare,
                    icon: const Icon(Icons.share_outlined),
                    onPressed: () =>
                        shareAssets(context, ref, session, _selected.toList()),
                  ),
                  IconButton(
                    tooltip: l.timelineScreenAddToFavorites,
                    icon: const Icon(Icons.star_border),
                    onPressed: () => _act(BulkRequestActionEnum.favorite),
                  ),
                  IconButton(
                    tooltip: l.timelineScreenDelete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _confirmDelete,
                  ),
                  PopupMenuButton<String>(
                    tooltip: l.timelineScreenMore,
                    onSelected: (choice) => _more(choice, session),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'save',
                        child: Text(l.shareSheetSaveToPhone),
                      ),
                      PopupMenuItem(value: 'cull', child: Text(l.cullTitle)),
                      PopupMenuItem(
                        value: 'archive',
                        child: Text(l.timelineScreenArchive),
                      ),
                      PopupMenuItem(
                        value: 'tag',
                        child: Text(l.timelineScreenAddTag),
                      ),
                      PopupMenuItem(
                        value: 'dates',
                        child: Text(l.timelineScreenDateTimeMenu),
                      ),
                      PopupMenuItem(
                        value: 'locations',
                        child: Text(l.timelineScreenLocationMenu),
                      ),
                      PopupMenuItem(
                        value: 'vault',
                        child: Text(l.timelineScreenMoveToVault),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const WaitingStrip(),
          Expanded(child: body),
        ],
      ),
    );
  }
}

/// The months and photos of any store: the library, an album or a partner's library.
class TimelineGrid extends StatelessWidget {
  const TimelineGrid({
    super.key,
    required this.store,
    required this.session,
    required this.selected,
    this.onCull,
    required this.onToggle,
    required this.onOpen,
    this.header,
    this.onRefresh,
  });

  final Widget? header;

  /// Also asked when the grid is pulled down, beside reloading the photos.
  final Future<void> Function()? onRefresh;
  final TimelineStore store;
  final Session session;
  final Set<String> selected;

  /// Goes through the photos of a day; without it, a day offers nothing.
  final void Function(List<TimelineItem> items)? onCull;
  final void Function(String id) onToggle;
  final void Function(int index) onOpen;

  @override
  Widget build(BuildContext context) {
    final months = store.months ?? const <TimelineMonth>[];
    return LayoutBuilder(
      builder: (context, constraints) {
        const side = 12.0;
        final width = constraints.maxWidth - side * 2;
        return RefreshIndicator(
          color: Palette.gold,
          onRefresh: () async {
            await Future.wait([
              store.refresh(reloadLoaded: true),
              ?onRefresh?.call(),
            ]);
          },
          child: CustomScrollView(
            // Keeps nearby months loaded, and the scroll steady when returning.
            key: PageStorageKey(store),
            scrollCacheExtent: const ScrollCacheExtent.pixels(900),
            slivers: [
              if (header != null) SliverToBoxAdapter(child: header),
              for (final month in months)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: side),
                  sliver: _MonthSliver(
                    store: store,
                    month: month,
                    width: width,
                    session: session,
                    selected: selected,
                    onCull: onCull,
                    onToggle: onToggle,
                    onOpen: onOpen,
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          ),
        );
      },
    );
  }
}

class _MonthSliver extends ConsumerWidget {
  const _MonthSliver({
    required this.store,
    required this.month,
    required this.width,
    required this.session,
    required this.selected,
    this.onCull,
    required this.onToggle,
    required this.onOpen,
  });

  final TimelineStore store;
  final TimelineMonth month;
  final double width;
  final Session session;
  final Set<String> selected;

  /// Goes through the photos of a day; without it, a day offers nothing.
  final void Function(List<TimelineItem> items)? onCull;
  final void Function(String id) onToggle;
  final void Function(int index) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final items = month.items;
    if (items == null) {
      // Built only when this month comes near the screen, which is when it loads.
      return SliverList.builder(
        itemCount: 1,
        itemBuilder: (context, _) {
          if (!month.loading && !month.failed) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => store.load(month),
            );
          }
          return SizedBox(
            height: estimateMonthHeight(
              month.count,
              width,
              settings.perRow,
              true,
            ),
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 26, left: 6),
                child: month.failed
                    ? TextButton(
                        onPressed: () => store.load(month),
                        child: Text(
                          l.timelineScreenMonthFailed(formatMonth(month.month)),
                        ),
                      )
                    : _MonthTitle(formatMonth(month.month), count: month.count),
              ),
            ),
          );
        },
      );
    }

    final rows = layoutMonth(
      items,
      start: store.startOf(month),
      width: width,
      monthLabel: formatMonth(month.month),
      dayLabel: formatDay,
      perRow: settings.perRow,
      byDay: settings.groupByDay,
      withMosaic: true,
      count: month.count,
    );
    final side = settings.perRow > 0
        ? (width - gap * (settings.perRow - 1)) / settings.perRow
        : rowHeightFor(width);
    final radius = (side * 0.16).clamp(6.0, 18.0);
    final text = Theme.of(context).textTheme;
    return SliverList.builder(
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final row = rows[index];
        return switch (row) {
          HeaderRow(:final label, :final isMonth, :final count) => SizedBox(
            height: row.height,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: isMonth ? 12 : 6,
                  left: 6,
                  right: isMonth ? 6 : 0,
                ),
                child: isMonth
                    ? _MonthTitle(label, count: count)
                    : Row(
                        children: [
                          Expanded(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodyMedium?.copyWith(
                                color: Palette.haze,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (onCull != null)
                            IconButton(
                              tooltip: l.cullTitle,
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 34,
                              ),
                              iconSize: 18,
                              icon: Icon(
                                Icons.checklist_rtl,
                                color: Palette.dim,
                              ),
                              onPressed: () => onCull!([
                                for (final item in items)
                                  if (formatDay(item.localAt) == label) item,
                              ]),
                            ),
                        ],
                      ),
              ),
            ),
          ),
          TilesRow(:final tiles) => Padding(
            padding: const EdgeInsets.only(bottom: gap),
            child: SizedBox(
              height: row.height,
              child: Row(
                children: [
                  for (var i = 0; i < tiles.length; i++) ...[
                    if (i > 0) const SizedBox(width: gap),
                    _TileView(
                      tile: tiles[i],
                      height: row.height,
                      radius: radius,
                      session: session,
                      isSelected: selected.contains(tiles[i].item.id),
                      selecting: selected.isNotEmpty,
                      onToggle: onToggle,
                      onOpen: onOpen,
                    ),
                  ],
                ],
              ),
            ),
          ),
          BlockRow(:final tiles) => Padding(
            padding: const EdgeInsets.only(bottom: gap),
            child: SizedBox(
              height: row.height,
              child: Stack(
                children: [
                  for (final tile in tiles)
                    Positioned(
                      left: tile.left,
                      top: tile.top,
                      child: _TileView(
                        tile: tile,
                        height: tile.height,
                        radius: tile.height > side ? 22 : radius,
                        session: session,
                        isSelected: selected.contains(tile.item.id),
                        selecting: selected.isNotEmpty,
                        onToggle: onToggle,
                        onOpen: onOpen,
                      ),
                    ),
                ],
              ),
            ),
          ),
        };
      },
    );
  }
}

class _TileView extends StatelessWidget {
  const _TileView({
    required this.tile,
    required this.height,
    this.radius = 18,
    required this.session,
    required this.isSelected,
    required this.selecting,
    required this.onToggle,
    required this.onOpen,
  });

  final Tile tile;
  final double height;
  final double radius;
  final Session session;
  final bool isSelected;
  final bool selecting;
  final void Function(String id) onToggle;
  final void Function(int index) onOpen;

  @override
  Widget build(BuildContext context) {
    final item = tile.item;
    final pixels = (tile.width * MediaQuery.devicePixelRatioOf(context))
        .round();
    return GestureDetector(
      onTap: () => selecting ? onToggle(item.id) : onOpen(tile.index),
      onLongPress: () {
        HapticFeedback.selectionClick();
        onToggle(item.id);
      },
      child: SizedBox(
        width: tile.width,
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(
                color: Palette.light
                    ? const Color(0x1428181A)
                    : const Color(0x14FFFFFF),
              ),
              AnimatedPadding(
                duration: const Duration(milliseconds: 120),
                padding: EdgeInsets.all(isSelected ? 8 : 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(
                    isSelected ? radius * 0.6 : 0,
                  ),
                  child: AssetPicture(
                    session: session,
                    id: item.id,
                    version: previewVersion(item.blurhash),
                    memCacheWidth: pixels,
                    fit: BoxFit.cover,
                    error: Icon(
                      Icons.broken_image_outlined,
                      color: Palette.dim,
                    ),
                  ),
                ),
              ),
              // A hairline keeps light photos apart from a light ground.
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(
                      width: 0.5,
                      color: Palette.light
                          ? const Color(0x14000000)
                          : const Color(0x1FFFFFFF),
                    ),
                  ),
                ),
              ),
              if (item.kind == TimelineItemKindEnum.video)
                Positioned(
                  right: 7,
                  bottom: 7,
                  child: _VideoBadge(durationMs: item.durationMs),
                ),
              if (item.stackSize != null)
                Positioned(
                  right: 5,
                  bottom: 5,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${item.stackSize}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.burst_mode,
                        size: 18,
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
              if (item.isPanorama == true)
                Positioned(
                  right: 5,
                  top: 5,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      '360°',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              if (item.isLive == true)
                const Positioned(
                  right: 5,
                  top: 5,
                  child: Icon(
                    Icons.motion_photos_on,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              if (item.isFavorite)
                Positioned(
                  left: 5,
                  bottom: 5,
                  // White with a soft shadow: it sits on the photo, whatever its colours.
                  child: const Icon(
                    Icons.star_rounded,
                    size: 19,
                    color: Colors.white,
                    shadows: [Shadow(color: Color(0x99000000), blurRadius: 4)],
                  ),
                ),
              if (isSelected)
                Positioned(
                  left: 4,
                  top: 4,
                  child: Icon(
                    Icons.check_circle,
                    size: 22,
                    color: Palette.gold,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A video's length on its tile, on a dark pill that reads over any photo.
class _VideoBadge extends StatelessWidget {
  const _VideoBadge({required this.durationMs});

  final int? durationMs;

  @override
  Widget build(BuildContext context) {
    final ms = durationMs;
    return Container(
      height: 22,
      padding: EdgeInsets.fromLTRB(5, 0, ms == null ? 5 : 8, 0),
      decoration: BoxDecoration(
        color: const Color(0x8C000000),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.play_arrow_rounded, size: 15, color: Colors.white),
          if (ms != null) ...[
            const SizedBox(width: 1),
            Text(
              formatDuration(ms),
              style: const TextStyle(
                fontFamily: 'Inter Tight',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.white,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The month as the library's title: its name in the serif, the year quieter beside it, and how
/// many items it holds on the right.
class _MonthTitle extends StatelessWidget {
  const _MonthTitle(this.label, {this.count});

  final String label;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final cut = label.lastIndexOf(' ');
    final name = cut > 0 ? label.substring(0, cut) : label;
    final year = cut > 0 ? label.substring(cut + 1) : '';
    final quiet = TextStyle(
      fontFamily: 'Inter Tight',
      fontSize: 17,
      fontWeight: FontWeight.w500,
      letterSpacing: 0,
      color: Palette.haze,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: name),
                if (year.isNotEmpty) TextSpan(text: '  $year', style: quiet),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: sceneSerif(38),
          ),
        ),
        if (count != null)
          Text(
            l.storiesStripItems(count!),
            style: quiet.copyWith(fontSize: 13),
          ),
      ],
    );
  }
}
