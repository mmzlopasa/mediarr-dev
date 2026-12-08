import 'dart:async';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../services/session.dart';
import 'colors.dart';

/// What a photo gives the screen it leads: one accent and a soft wash of its colours.
class SceneLook {
  const SceneLook(this.colors, this.wash);

  final SceneColors colors;

  /// The photo shrunk and blurred, [blurSide] pixels square; drawn large behind the screen.
  final ui.Image wash;
}

/// Side of the thumbnail a look is read from: small enough to read in a moment.
const _readSide = 64;

/// Looks per photo, read once off the main thread and kept while the app runs.
abstract final class SceneLooks {
  static const _keep = 80;
  static final _pending = <String, Future<SceneLook?>>{};
  static final _done = <String, SceneLook>{};

  static String _key(Session session, String id, String? version) =>
      '${session.serverUrl}/$id/${version ?? ''}';

  /// The look when it has already been read, so a screen can show it at once.
  static SceneLook? peek(Session session, String id, {String? version}) =>
      _done[_key(session, id, version)];

  /// Reads the look of a photo from its small thumbnail. Null when the picture cannot be read, and
  /// the screen keeps the brand's gold.
  static Future<SceneLook?> of(Session session, String id, {String? version}) {
    final key = _key(session, id, version);
    final done = _done.remove(key);
    if (done != null) {
      _done[key] = done;
      return SynchronousFuture(done);
    }
    return _pending.putIfAbsent(key, () async {
      try {
        final look = await _read(session, id, version);
        if (look != null) {
          _done[key] = look;
          while (_done.length > _keep) {
            _done.remove(_done.keys.first);
          }
        }
        return look;
      } finally {
        unawaited(Future<void>.microtask(() => _pending.remove(key)));
      }
    });
  }

  @visibleForTesting
  static void clear() {
    _pending.clear();
    _done.clear();
  }

  static ImageProvider _provider(Session session, String id, String? version) {
    final url = session.thumbnailUrl(id, version: version);
    final ImageProvider source = session.keepOnDisk
        ? CachedNetworkImageProvider(
            url,
            headers: session.headers,
            cacheKey:
                '${session.serverUrl}/$id/s${version == null ? '' : '/$version'}',
          )
        : NetworkImage(url, headers: session.headers);
    return ResizeImage(source, width: _readSide, policy: ResizeImagePolicy.fit);
  }

  static Future<SceneLook?> _read(
    Session session,
    String id,
    String? version,
  ) async {
    final pixels = await _pixels(_provider(session, id, version));
    if (pixels == null) return null;
    final (rgba, width, height) = pixels;
    final (accent, wash) = await compute(_analyse, (rgba, width, height));
    final image = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      wash,
      blurSide,
      blurSide,
      ui.PixelFormat.rgba8888,
      image.complete,
    );
    return SceneLook(liftAccent(Color(accent)), await image.future);
  }

  static Future<(Uint8List, int, int)?> _pixels(ImageProvider provider) {
    final done = Completer<(Uint8List, int, int)?>();
    final stream = provider.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) async {
        stream.removeListener(listener);
        try {
          final data = await info.image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          done.complete(
            data == null
                ? null
                : (
                    data.buffer.asUint8List(),
                    info.image.width,
                    info.image.height,
                  ),
          );
        } catch (_) {
          if (!done.isCompleted) done.complete(null);
        } finally {
          info.dispose();
        }
      },
      onError: (_, _) {
        stream.removeListener(listener);
        if (!done.isCompleted) done.complete(null);
      },
    );
    stream.addListener(listener);
    return done.future;
  }
}

(int, Uint8List) _analyse((Uint8List, int, int) input) {
  final (rgba, width, height) = input;
  return (pickAccent(rgba), blurPixels(rgba, width, height));
}
