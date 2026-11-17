import 'dart:async';

import 'package:flutter/foundation.dart';

import 'hr_api.dart';
import 'realtime_service.dart';

/// Profile photos, downloaded once per person and kept in memory. When the
/// server says someone's profile changed (e.g. a new photo), it is fetched
/// again, so pictures update live everywhere.
class AvatarCache extends ChangeNotifier {
  AvatarCache(this._api, RealtimeService realtime) {
    _sub = realtime.events.listen((e) {
      if (e.type != 'employee') return;
      if (e.userId != null) {
        evict(e.userId!);
      } else {
        _photos.clear();
        notifyListeners();
      }
    });
  }

  final HrApi _api;
  final _photos = <String, Uint8List?>{};
  final _loading = <String, Future<void>>{};
  late final StreamSubscription<RealtimeEvent> _sub;

  /// The photo if it has been loaded (null = none or not loaded yet).
  Uint8List? peek(String userId) => _photos[userId];

  /// Starts loading a person's photo if it isn't known yet.
  void ensure(String userId) {
    if (_photos.containsKey(userId) || _loading.containsKey(userId)) return;
    _loading[userId] = _api.avatar(userId).then((bytes) {
      _photos[userId] = bytes;
      _loading.remove(userId);
      notifyListeners();
    });
  }

  /// Use right after uploading, so the new photo shows instantly.
  void put(String userId, Uint8List? bytes) {
    _photos[userId] = bytes;
    notifyListeners();
  }

  void evict(String userId) {
    _photos.remove(userId);
    _loading.remove(userId);
    notifyListeners();
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
