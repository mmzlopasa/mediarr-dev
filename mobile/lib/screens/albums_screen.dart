import '../motion.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediarr_api/api.dart';

import '../l10n/l10n.dart';
import '../services/session.dart';
import '../scene/lead.dart';
import '../scene/scene.dart';
import '../theme.dart';
import 'asset_picture.dart';
import 'album_screen.dart';
import 'app_header.dart';
import 'album_sheets.dart';

enum _Owner { all, shared, mine }

/// Which albums a search and filter leave.
List<Album> visibleAlbums(
  List<Album> albums, {
  required String search,
  required bool? mine,
}) {
  final wanted = search.trim().toLowerCase();
  return [
    for (final album in albums)
      // Albums inside others are on the page of the one they are in; a search finds all.
      if ((wanted.isNotEmpty || album.parentId == null) &&
          album.title.toLowerCase().contains(wanted) &&
          (mine == null || (album.role == AlbumRoleEnum.owner) == mine))
        album,
  ];
}

/// How many albums are inside one, in words.
String albumsInside(int count) => l.albumsScreenInside(count);

class AlbumsScreen extends ConsumerStatefulWidget {
  const AlbumsScreen({super.key});

  @override
  ConsumerState<AlbumsScreen> createState() => _AlbumsScreenState();
}

class _AlbumsScreenState extends ConsumerState<AlbumsScreen> {
  List<Album>? _albums;
  bool _failed = false;
  String _sort = 'updated';
  String _search = '';
  _Owner _owner = _Owner.all;
  bool _grid = true;
  bool _filtersOpen = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    // What other people share or change appears without reloading.
    _poll = Timer.periodic(const Duration(seconds: 10), (_) => _load());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final session = ref.read(sessionProvider).value;
    if (session == null) return;
    try {
      final albums = await session.api.listAlbums(sort: _sort);
      if (mounted) {
        setState(() {
          _albums = albums ?? const [];
          _failed = false;
        });
      }
    } on ApiException {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _create(Session session) async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _NewAlbumSheet(session: session),
    );
    if (created == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider).value;
    if (session == null) return const SizedBox.shrink();
    final all = _albums;
    final albums = all == null
        ? null
        : visibleAlbums(
            all,
            search: _search,
            mine: switch (_owner) {
              _Owner.all => null,
              _Owner.shared => false,
              _Owner.mine => true,
            },
          );

    // The first album leads the screen: its cover gives the colours.
    final featured = albums != null && albums.isNotEmpty && _grid
        ? albums.first
        : null;
    leadScene(
      context,
      ref,
      SceneSlot.albums,
      (albums != null && albums.isNotEmpty) ? albums.first.coverAssetId : null,
    );

    Widget body;
    if (albums == null) {
      body = _failed
          ? EmptyMessage(
              icon: Icons.cloud_off,
              text: l.albumsScreenLoadFailed,
              action: GoldButton(
                label: l.albumsScreenTryAgain,
                onPressed: _load,
              ),
            )
          : const _AlbumsSkeleton();
    } else if (albums.isEmpty) {
      body = EmptyMessage(
        icon: Icons.photo_album_outlined,
        text: all!.isEmpty ? l.albumsScreenNoAlbums : l.albumsScreenNoMatch,
      );
    } else {
      final rest = featured == null ? albums : albums.sublist(1);
      body = RefreshIndicator(
        color: Palette.gold,
        onRefresh: _load,
        child: _grid
            ? CustomScrollView(
                slivers: [
                  if (featured != null)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                      sliver: SliverToBoxAdapter(
                        child: SizedBox(
                          height: 214,
                          child: _FeaturedAlbum(
                            album: featured,
                            session: session,
                            onReturn: _load,
                          ),
                        ),
                      ),
                    ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 120),
                    sliver: SliverGrid.builder(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 220,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 0.74,
                          ),
                      itemCount: rest.length,
                      itemBuilder: (context, index) => Rise(
                        id: 'album ${rest[index].id}',
                        index: index,
                        child: _AlbumTile(
                          album: rest[index],
                          session: session,
                          onReturn: _load,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 120),
                itemCount: albums.length,
                itemBuilder: (context, index) => _AlbumRow(
                  album: albums[index],
                  session: session,
                  onReturn: _load,
                ),
              ),
      );
    }

    final sortNames = {
      'updated': l.albumsScreenSortUpdated,
      'title': l.albumsScreenName,
      'date': l.albumsScreenSortDate,
    };
    final scene = SceneAccent.of(context);
    Widget chip(String label, _Owner value) {
      final on = _owner == value;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Semantics(
          button: true,
          selected: on,
          child: GestureDetector(
            onTap: () => setState(() => _owner = value),
            child: AnimatedContainer(
              duration: motionOff(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? scene.accent : glassFill,
                borderRadius: BorderRadius.circular(22),
                border: on ? null : Border.all(color: glassEdge, width: 0.5),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'Inter Tight',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: on ? scene.deep : Palette.ink,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppHeader(
            title: l.albumsScreenTitle,
            actionLabel: l.albumsScreenNew,
            onAction: () => _create(session),
            bell: false,
            actions: [
              GlassCircle(
                tooltip: l.albumsScreenSearchFilter,
                selected: _filtersOpen,
                icon: const Icon(Icons.search),
                onPressed: () => setState(() {
                  _filtersOpen = !_filtersOpen;
                  if (!_filtersOpen) _search = '';
                }),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(
              children: [
                Expanded(
                  // The chips scroll sideways; the right edge fades out so
                  // a chip that does not fit reads as more, not as cut off.
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [Colors.black, Colors.black, Colors.transparent],
                      stops: [0, 0.88, 1],
                    ).createShader(bounds),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.only(right: 24),
                      child: Row(
                        children: [
                          chip(l.albumsScreenAll, _Owner.all),
                          chip(l.albumsScreenSharedWithMe, _Owner.shared),
                          chip(l.albumsScreenMine, _Owner.mine),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  tooltip: l.albumsScreenSort,
                  onSelected: (value) {
                    setState(() => _sort = value);
                    _load();
                  },
                  itemBuilder: (_) => [
                    for (final entry in sortNames.entries)
                      CheckedPopupMenuItem(
                        value: entry.key,
                        checked: entry.key == _sort,
                        child: Text(entry.value),
                      ),
                  ],
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: glassFill,
                      border: Border.all(color: glassEdge, width: 0.5),
                    ),
                    child: Icon(Icons.swap_vert, size: 21, color: Palette.ink),
                  ),
                ),
                const SizedBox(width: 8),
                GlassCircle(
                  tooltip: _grid
                      ? l.albumsScreenShowList
                      : l.albumsScreenShowGrid,
                  icon: Icon(_grid ? Icons.view_list : Icons.grid_view),
                  onPressed: () => setState(() => _grid = !_grid),
                ),
              ],
            ),
          ),
          if (_filtersOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: TextField(
                autofocus: true,
                onChanged: (value) => setState(() => _search = value),
                decoration: InputDecoration(
                  hintText: l.albumsScreenSearchAlbums,
                  prefixIcon: const Icon(Icons.search),
                ),
              ),
            ),
          const SizedBox(height: 12),
          Expanded(child: body),
        ],
      ),
    );
  }
}

/// What is said under an album's title: how much it holds, and whose it is when not one's own.
String _albumLine(Album album) => [
  l.albumsScreenItems(album.assetCount),
  if ((album.childCount ?? 0) > 0) albumsInside(album.childCount!),
  if (album.isSmart) l.albumsScreenSmart,
  if (album.role != AlbumRoleEnum.owner) album.ownerName,
].join(' · ');

Future<void> _openAlbum(
  BuildContext context,
  Album album,
  VoidCallback onReturn,
) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AlbumScreen(albumId: album.id, title: album.title),
    ),
  );
  onReturn();
}

Widget _cover(
  Session session,
  String? cover,
  double width,
  BuildContext context,
) {
  final broken = Icon(Icons.broken_image_outlined, color: Palette.dim);
  if (cover == null) {
    return Center(
      child: Icon(Icons.photo_album_outlined, color: Palette.dim, size: 32),
    );
  }
  return AssetPicture(
    session: session,
    id: cover,
    fit: BoxFit.cover,
    memCacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).round(),
    error: broken,
  );
}

/// Grey shapes where the albums will be, while they load.
class _AlbumsSkeleton extends StatelessWidget {
  const _AlbumsSkeleton();

  @override
  Widget build(BuildContext context) {
    final fill = Palette.light
        ? const Color(0x1428181A)
        : const Color(0x14FFFFFF);
    Widget block(double height, double radius) => Container(
      height: height,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
      children: [
        block(214, 32),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: block(232, 28)),
            const SizedBox(width: 10),
            Expanded(child: block(232, 28)),
          ],
        ),
      ],
    );
  }
}

/// The album that leads: a wide card with its title in the serif and who it is shared with.
class _FeaturedAlbum extends StatelessWidget {
  const _FeaturedAlbum({
    required this.album,
    required this.session,
    required this.onReturn,
  });

  final Album album;
  final Session session;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final shared = album.members.length;
    return PhotoCard(
      radius: 32,
      titleSize: 34,
      title: album.title,
      subtitle: _albumLine(album),
      semanticsLabel: album.title,
      onTap: () => _openAlbum(context, album, onReturn),
      picture: _cover(
        session,
        album.coverAssetId,
        MediaQuery.sizeOf(context).width,
        context,
      ),
      trailing: shared > 0
          ? Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: const Color(0x33FFFFFF),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: const Color(0x2EFFFFFF), width: 0.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.people_outline,
                    size: 15,
                    color: Color(0xFFFFF5EF),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '$shared',
                    style: const TextStyle(
                      fontFamily: 'Inter Tight',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFFFF5EF),
                    ),
                  ),
                ],
              ),
            )
          : null,
    );
  }
}

class _AlbumRow extends StatelessWidget {
  const _AlbumRow({
    required this.album,
    required this.session,
    required this.onReturn,
  });

  final Album album;
  final Session session;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final details = [
      l.albumsScreenItems(album.assetCount),
      if ((album.childCount ?? 0) > 0) albumsInside(album.childCount!),
      if (album.isSmart) l.albumsScreenSmart,
      if (album.role == AlbumRoleEnum.owner)
        l.albumsScreenOwned
      else
        album.ownerName,
    ].join(' • ');
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => _openAlbum(context, album, onReturn),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Container(
                width: 84,
                height: 84,
                color: Palette.bg3,
                child: _cover(session, album.coverAssetId, 84, context),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: sceneSerif(23),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    details,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(color: Palette.haze),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// An album as a tall card: its cover, and at its foot the cover's own colours, softened, under
/// the title. The softness is read once from a tiny thumbnail, never blurred live.
class _AlbumTile extends StatelessWidget {
  const _AlbumTile({
    required this.album,
    required this.session,
    required this.onReturn,
  });

  final Album album;
  final Session session;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(28);
    return Semantics(
      button: true,
      label: album.title,
      child: GestureDetector(
        onTap: () => _openAlbum(context, album, onReturn),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            boxShadow: const [
              BoxShadow(
                color: Color(0x80000000),
                blurRadius: 40,
                spreadRadius: -22,
                offset: Offset(0, 24),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: shape,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ColoredBox(
                    color: Palette.bg3,
                    child: _cover(session, album.coverAssetId, 200, context),
                  ),
                ),
                SizedBox(
                  height: 70,
                  child: SceneLookBuilder(
                    session: session,
                    assetId: album.coverAssetId,
                    builder: (context, look) => Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: Palette.bg2),
                        if (look != null)
                          ColorFiltered(
                            colorFilter: const ColorFilter.matrix([
                              0.42, 0, 0, 0, 0, //
                              0, 0.42, 0, 0, 0, //
                              0, 0, 0.42, 0, 0, //
                              0, 0, 0, 1, 0, //
                            ]),
                            child: RawImage(
                              image: look.wash,
                              fit: BoxFit.fill,
                              filterQuality: FilterQuality.high,
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(15, 12, 12, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                album.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: sceneSerif(
                                  22,
                                  color: look == null
                                      ? Palette.ink
                                      : const Color(0xFFFFF5EF),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                _albumLine(album),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter Tight',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: look == null
                                      ? Palette.haze
                                      : const Color(0xD1FFF5EF),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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

class _NewAlbumSheet extends StatefulWidget {
  const _NewAlbumSheet({required this.session});

  final Session session;

  @override
  State<_NewAlbumSheet> createState() => _NewAlbumSheetState();
}

class _NewAlbumSheetState extends State<_NewAlbumSheet> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  bool _smart = false;
  AlbumRules _rules = AlbumRules();
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final navigator = Navigator.of(context);
    try {
      await widget.session.api.createAlbum(
        AlbumCreate(
          title: _title.text.trim(),
          description: _description.text.trim(),
          rules: _smart ? _rules : null,
        ),
      );
      navigator.pop(true);
    } on ApiException catch (cause) {
      if (mounted) {
        setState(() => _error = cause.message ?? l.albumsScreenNotCreated);
      }
    }
  }

  @override
  Widget build(BuildContext context) => SheetFrame(
    title: l.albumsScreenNewAlbum,
    children: [
      TextField(
        controller: _title,
        maxLength: 200,
        decoration: InputDecoration(labelText: l.albumsScreenName),
      ),
      TextField(
        controller: _description,
        decoration: InputDecoration(labelText: l.albumsScreenDescription),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(l.albumsScreenSmartAlbum),
        value: _smart,
        onChanged: (value) => setState(() => _smart = value),
      ),
      if (_smart)
        RulesEditor(
          session: widget.session,
          rules: _rules,
          onChanged: (value) => _rules = value,
        ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_error!, style: TextStyle(color: Palette.err)),
        ),
      const SizedBox(height: 12),
      GoldButton(label: l.albumsScreenCreate, onPressed: _create),
    ],
  );
}
