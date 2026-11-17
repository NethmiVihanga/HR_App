import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/config/api_config.dart';

class RealtimeEvent {
  const RealtimeEvent(this.type, [this.userId]);

  /// attendance | leave | employee | payroll | payslip | announcement |
  /// holiday | settings — or 'reconnected' after a dropped connection.
  final String type;
  final String? userId;
}

/// Re-broadcasts "something changed" events from the API. Screens listen and
/// re-fetch, so every device stays in sync.
///
/// They arrive one of two ways, chosen by the server (see `/api/health`):
/// a WebSocket kept open to a normal server, or — on serverless hosting,
/// where nothing can stay connected — silent Firebase messages that
/// [PushService] passes to [deliver].
class RealtimeService extends ChangeNotifier {
  final _events = StreamController<RealtimeEvent>.broadcast();
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _retry;
  String? _token;
  int _attempt = 0;
  bool _connected = false;
  bool _everConnected = false;
  bool _viaPush = false;

  Stream<RealtimeEvent> get events => _events.stream;
  bool get connected => _connected;

  /// True when the server sends changes as silent pushes, not a WebSocket.
  bool get viaPush => _viaPush;
  set viaPush(bool value) {
    if (_viaPush == value) return;
    _viaPush = value;
    final token = _token;
    if (token != null) {
      _token = null;
      connect(token);
    }
  }

  void connect(String token) {
    if (_token == token && (_connected || _channel != null)) return;
    _token = token;
    _attempt = 0;
    if (_viaPush) {
      _retry?.cancel();
      _closeChannel();
      _setConnected(true);
      return;
    }
    _open();
  }

  /// A silent "something changed" push from the server.
  void deliver(String type, String? userId) {
    if (_token == null) return;
    _events.add(
      RealtimeEvent(type, userId == null || userId.isEmpty ? null : userId),
    );
  }

  /// The app is back on screen. Pushes can be missed while it was in the
  /// background, so screens refresh (as after a dropped WebSocket).
  void resumed() {
    if (_token != null && _viaPush) {
      _events.add(const RealtimeEvent('reconnected'));
    }
  }

  void disconnect() {
    _token = null;
    _retry?.cancel();
    _closeChannel();
    _everConnected = false;
    _setConnected(false);
  }

  void _open() {
    final token = _token;
    if (token == null) return;
    _closeChannel();
    final uri = Uri.parse(
      ApiConfig.wsUrl,
    ).replace(queryParameters: {'token': token});
    final channel = WebSocketChannel.connect(uri);
    _channel = channel;

    channel.ready.then((_) {
      if (_channel != channel) return;
      _attempt = 0;
      _setConnected(true);
      // Anything may have changed while we were offline.
      if (_everConnected) _events.add(const RealtimeEvent('reconnected'));
      _everConnected = true;
    }, onError: (_) => _scheduleRetry(channel));

    _sub = channel.stream.listen(
      (raw) {
        try {
          final msg = jsonDecode(raw as String) as Map<String, dynamic>;
          final type = msg['type'] as String?;
          if (type != null && type != 'hello') {
            _events.add(RealtimeEvent(type, msg['userId'] as String?));
          }
        } catch (_) {
          // ignore malformed frames
        }
      },
      onDone: () => _scheduleRetry(channel),
      onError: (_) => _scheduleRetry(channel),
      cancelOnError: true,
    );
  }

  void _scheduleRetry(WebSocketChannel channel) {
    if (_channel != channel) return;
    _setConnected(false);
    if (_token == null) return;
    _retry?.cancel();
    final seconds = math.min(30, 1 << math.min(_attempt, 5));
    _attempt++;
    _retry = Timer(Duration(seconds: seconds), _open);
  }

  void _closeChannel() {
    _sub?.cancel();
    _sub = null;
    _channel?.sink.close();
    _channel = null;
  }

  void _setConnected(bool value) {
    if (_connected == value) return;
    _connected = value;
    notifyListeners();
  }

  @override
  void dispose() {
    disconnect();
    _events.close();
    super.dispose();
  }
}
