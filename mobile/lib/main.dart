import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app/app.dart';
import 'data/services/api_client.dart';
import 'data/services/avatar_cache.dart';
import 'data/services/hr_api.dart';
import 'data/services/push_service.dart';
import 'data/services/realtime_service.dart';
import 'data/services/session_storage.dart';
import 'state/auth_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final client = ApiClient();
  final api = HrApi(client);
  final realtime = RealtimeService();
  // Silent pushes carry live updates when the API runs serverless.
  final push = PushService(api)..onLive = realtime.deliver;
  await push.init();

  runApp(
    MultiProvider(
      providers: [
        Provider<HrApi>.value(value: api),
        ChangeNotifierProvider<RealtimeService>.value(value: realtime),
        ChangeNotifierProvider(create: (_) => AvatarCache(api, realtime)),
        ChangeNotifierProvider(
          create: (_) =>
              AuthController(client, api, SessionStorage(), realtime, push),
        ),
      ],
      child: const I4MatrixApp(),
    ),
  );
}
