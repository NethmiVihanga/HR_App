import 'package:flutter/foundation.dart';

import '../data/models/app_user.dart';
import '../data/models/hr_models.dart' show CodeInfo;
import '../data/services/api_client.dart';
import '../data/services/hr_api.dart';
import '../data/services/push_service.dart';
import '../data/services/realtime_service.dart';
import '../data/services/session_storage.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthController extends ChangeNotifier {
  AuthController(
    this._client,
    this._api,
    this._storage,
    this._realtime, [
    this._push,
  ]) {
    _client.onUnauthorized = _onSessionExpired;
  }

  final ApiClient _client;
  final HrApi _api;
  final SessionStorage _storage;
  final RealtimeService _realtime;

  /// Phone push notifications (Android); null in tests.
  final PushService? _push;

  /// Called when the API rejects our token mid-session (e.g. HR deactivated
  /// the account). The app shell routes back to the login screen.
  VoidCallback? onExpired;

  AuthStatus _status = AuthStatus.unknown;
  AppUser? _user;
  String? _lastEmail;
  bool _expired = false;

  AuthStatus get status => _status;
  AppUser? get user => _user;
  String? get lastEmail => _lastEmail;
  bool get isAuthenticated => _status == AuthStatus.authenticated;
  bool get isAdmin => _user?.isAdmin ?? false;

  /// True once, right after a session expired — the login screen explains why.
  bool consumeExpired() {
    final v = _expired;
    _expired = false;
    return v;
  }

  Future<void> restoreSession() async {
    _lastEmail = await _storage.readLastEmail();
    final stored = await _storage.readToken();
    if (stored == null) return _setSignedOut();
    _client.token = stored;
    try {
      _user = await _api.me();
      _status = AuthStatus.authenticated;
      _realtime.connect(stored);
      notifyListeners();
      _push?.register();
    } on ApiException catch (e) {
      // Forget the token only if the server rejected it; keep it on network
      // errors so the next launch can try again.
      if (e.isUnauthorized) await _storage.clearToken();
      _client.token = null;
      _setSignedOut();
    }
  }

  Future<void> login({
    required String email,
    required String password,
    bool remember = true,
  }) async {
    final result = await _api.login(email, password);
    _client.token = result.token;
    _user = result.user;
    _status = AuthStatus.authenticated;
    _lastEmail = result.user.email;
    await _storage.saveLastEmail(result.user.email);
    if (remember) {
      await _storage.saveToken(result.token);
    } else {
      await _storage.clearToken();
    }
    _realtime.connect(result.token);
    notifyListeners();
    _push?.register();
  }

  /// Self-registration: a code is emailed; verifying it activates the account
  Future<({AppUser user, CodeInfo verification})> register(
    Map<String, dynamic> body,
  ) async {
    final result = await _api.register(body);
    _lastEmail = result.user.email;
    await _storage.saveLastEmail(result.user.email);
    return result;
  }

  /// Signed-in password change. The server signs out other devices and
  /// returns a fresh token for this one.
  Future<void> changePassword(String current, String next) async {
    final token = await _api.changePassword(current, next);
    _client.token = token;
    if (await _storage.readToken() != null) await _storage.saveToken(token);
    _realtime.connect(token);
  }

  Future<void> refreshUser() async {
    _user = await _api.me();
    notifyListeners();
  }

  void setUser(AppUser user) {
    _user = user;
    notifyListeners();
  }

  Future<void> logout() async {
    await _push?.unregister(); // while still signed in
    await _storage.clearToken();
    _realtime.disconnect();
    _client.token = null;
    _setSignedOut();
  }

  Future<void> _onSessionExpired() async {
    if (!isAuthenticated) return;
    _expired = true;
    await logout();
    onExpired?.call();
  }

  void _setSignedOut() {
    _user = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }
}
