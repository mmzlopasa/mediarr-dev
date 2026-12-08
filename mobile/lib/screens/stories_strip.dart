import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediarr_api/api.dart';

import '../l10n/l10n.dart';
import '../scene/scene.dart';
import '../services/account_preferences.dart';
import '../services/session.dart';
import 'asset_picture.dart';
import 'memories_screen.dart';

String storyLabel(Memory memory, int thisYear) {
  if (memory.kind == MemoryKindEnum.week) return l.storiesStripLastWeek;
  final year = memory.year;
  if (memory.kind != MemoryKindEnum.onThisDay || year == null) {
    return memoryTitle(memory, DateTime(thisYear));
  }
  final years = thisYear - year;
  return l.storiesStripYearsAgo(years);
}

/// Memories above the timeline as stories: a row of tall cards, each playing as a story when
/// tapped, as on the web. Nothing shows when there are none.
class StoriesStrip extends ConsumerStatefulWidget {
  const StoriesStrip({super.key, required this.session});

  final Session session;

  @override
  ConsumerState<StoriesStrip> createState() => _StoriesStripState();
}

class _StoriesStripState extends ConsumerState<StoriesStrip> {
  List<Memory> _memories = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final memories = await widget.session.api.listMemories(
        date: localToday(DateTime.now()),
        smart: true,
      );
      if (!mounted) return;
      setState(() {
        _memories = [
          for (final memory in memories ?? const <Memory>[])
            if (memory.items.isNotEmpty) memory,
        ];
      });
    } on ApiException {
      // The timeline below reports a server that does not answer.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_memories.isEmpty) return const SizedBox.shrink();
    final now = DateTime.now();
    final thisYear = now.year;
    return SizedBox(
      height: 248 + 18 + 4,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
        clipBehavior: Clip.none,
        itemCount: _memories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final memory = _memories[index];
          final count = memory.items.length;
          return Semantics(
            button: true,
            label: storyLabel(memory, thisYear),
            child: GestureDetector(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  fullscreenDialog: true,
                  builder: (_) => StoryScreen(
                    secondsPerPicture:
                        ref
                            .read(accountPreferencesProvider)
                            .value
                            ?.memorySeconds ??
                        4,
                    session: widget.session,
                    memory: memory,
                    title: memoryTitle(memory, now),
                    onHidden: () => setState(() {
                      _memories = [
                        for (final other in _memories)
                          if (!identical(other, memory)) other,
                      ];
                    }),
                  ),
                ),
              ),
              // The first memory is the largest, as the screen's lead.
              child: SizedBox(
                width: index == 0 ? 186 : 150,
                child: StoryTile(
                  session: widget.session,
                  memory: memory,
                  title: storyLabel(memory, thisYear),
                  subtitle: l.storiesStripItems(count),
                  titleSize: index == 0 ? 27 : 23,
                  pictureWidth: index == 0 ? 186 : 150,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A memory as a tall card: its first picture, a shade at the foot and its title in the serif.
class StoryTile extends StatelessWidget {
  const StoryTile({
    super.key,
    required this.session,
    required this.memory,
    required this.title,
    required this.subtitle,
    this.titleSize = 23,
    this.pictureWidth = 186,
  });

  final Session session;
  final Memory memory;
  final String title;
  final String subtitle;
  final double titleSize;

  /// The width the picture is shown at, so it is decoded no larger.
  final double pictureWidth;

  @override
  Widget build(BuildContext context) => PhotoCard(
    radius: 28,
    titleSize: titleSize,
    title: title,
    subtitle: subtitle,
    picture: AssetPicture(
      session: session,
      id: memory.items.first.id,
      fit: BoxFit.cover,
      memCacheWidth: (pictureWidth * MediaQuery.devicePixelRatioOf(context))
          .round(),
      error: const SizedBox.shrink(),
    ),
  );
}
