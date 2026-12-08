import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The main places of the app that can be led by a photo.
enum SceneSlot { media, search, albums, library }

/// Which photo leads each main place: its colours become the screen's backdrop and accent. A place
/// with none keeps the quiet ground and the brand's gold.
final sceneLeadProvider =
    NotifierProvider<SceneLeadNotifier, Map<SceneSlot, String>>(
      SceneLeadNotifier.new,
    );

class SceneLeadNotifier extends Notifier<Map<SceneSlot, String>> {
  @override
  Map<SceneSlot, String> build() => const {};

  /// Sets the photo that leads [slot]; nothing changes, and nothing redraws, when it is the same.
  void lead(SceneSlot slot, String? id) {
    if (state[slot] == id) return;
    state = {
      for (final entry in state.entries)
        if (entry.key != slot) entry.key: entry.value,
      slot: ?id,
    };
  }
}

/// Tells the shell which photo leads a place, after the frame, so building never changes state.
void leadScene(
  BuildContext context,
  WidgetRef ref,
  SceneSlot slot,
  String? id,
) {
  if (ref.read(sceneLeadProvider)[slot] == id) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (context.mounted) ref.read(sceneLeadProvider.notifier).lead(slot, id);
  });
}
