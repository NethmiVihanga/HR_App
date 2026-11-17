import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:i4matrix_hr/data/services/api_client.dart';

/// Uses the real dart:io HTTP stack (the one Android/iOS use), which rejects
/// non-ASCII header values that a browser would let through.
void main() {
  late HttpServer server;
  final received = <String, String?>{};

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      received['x-client'] = req.headers.value('x-client');
      received['body'] = await utf8.decoder.bind(req).join();
      req.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'ok': true}));
      await req.response.close();
    });
  });

  tearDown(() => server.close(force: true));

  test('client name is a valid (ASCII) HTTP header value', () {
    expect(clientName.codeUnits.every((c) => c >= 0x20 && c < 0x7f), isTrue);
  });

  test('a POST reaches the server with the client header', () async {
    final api = ApiClient(baseUrl: 'http://127.0.0.1:${server.port}');
    final res = await api.post('/api/auth/register', {'name': 'Nethmi Vihanga'});

    expect(res['ok'], isTrue);
    expect(received['x-client'], clientName);
    expect(jsonDecode(received['body']!)['name'], 'Nethmi Vihanga');
  });

  test('an unreachable server becomes a readable ApiException', () async {
    final port = server.port;
    await server.close(force: true);
    final api = ApiClient(baseUrl: 'http://127.0.0.1:$port');
    await expectLater(api.get('/api/health'), throwsA(isA<ApiException>()));
  });
}
