import 'package:flutter_test/flutter_test.dart';
import 'package:i4matrix_hr/data/services/realtime_service.dart';

/// On serverless hosting, live updates arrive as silent pushes instead of a
/// WebSocket. Screens must see them exactly like socket events.
void main() {
  test('push mode: signed in, events pass through; resume refreshes', () async {
    final realtime = RealtimeService()..viaPush = true;
    final seen = <String>[];
    final sub = realtime.events.listen((e) => seen.add('${e.type}:${e.userId}'));

    realtime.deliver('leave', 'u1'); // not signed in yet: ignored
    realtime.connect('token');
    expect(realtime.connected, isTrue, reason: 'no socket needed');

    realtime.deliver('leave', 'u1');
    realtime.deliver('chat', '');
    realtime.resumed();
    await Future<void>.delayed(Duration.zero);
    expect(seen, ['leave:u1', 'chat:null', 'reconnected:null']);

    realtime.disconnect();
    realtime.deliver('leave', 'u1');
    await Future<void>.delayed(Duration.zero);
    expect(seen, hasLength(3), reason: 'signed out: ignored');
    expect(realtime.connected, isFalse);

    await sub.cancel();
    realtime.dispose();
  });

  test('socket mode: resume does not fake a refresh', () async {
    final realtime = RealtimeService();
    final seen = <String>[];
    final sub = realtime.events.listen((e) => seen.add(e.type));
    realtime.resumed();
    await Future<void>.delayed(Duration.zero);
    expect(seen, isEmpty);
    await sub.cancel();
    realtime.dispose();
  });
}
