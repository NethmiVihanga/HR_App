import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../../core/json.dart';

export '../../core/json.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.code, this.details});

  final String message;
  final int? statusCode;
  final String? code;

  /// Extra machine-readable info, e.g. {retryAfterSeconds: 42}.
  final Map<String, dynamic>? details;

  int? get retryAfterSeconds =>
      (details?['retryAfterSeconds'] as num?)?.toInt();

  bool get isUnauthorized => statusCode == 401;
  bool get isNetwork => statusCode == null;

  @override
  String toString() => message;
}

/// JSON client for the i4MatrixHR API. Holds the session token and reports
/// expired sessions through [onUnauthorized].
/// Shown in "new sign-in" security emails. HTTP header values must be plain
/// ASCII: Android/iOS reject anything else (e.g. "·") before the request is sent.
final String clientName = kIsWeb
    ? 'i4MatrixHR web app'
    : 'i4MatrixHR app - ${switch (defaultTargetPlatform) {
        TargetPlatform.android => 'Android',
        TargetPlatform.iOS => 'iPhone',
        TargetPlatform.windows => 'Windows',
        TargetPlatform.macOS => 'macOS',
        _ => 'Linux',
      }}';

class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String _baseUrl;

  String? token;
  void Function()? onUnauthorized;

  Future<Json> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);
  Future<Json> post(String path, [Json? body]) =>
      _send('POST', path, body: body ?? const {});
  Future<Json> put(String path, Json body) => _send('PUT', path, body: body);
  Future<Json> patch(String path, Json body) =>
      _send('PATCH', path, body: body);
  Future<Json> delete(String path) => _send('DELETE', path);

  /// Raw bytes (e.g. a profile photo); null when the server has none.
  Future<Uint8List?> getBytes(String path) async {
    try {
      final res = await _client
          .get(
            Uri.parse('$_baseUrl$path'),
            headers: {
              if (token != null) 'Authorization': 'Bearer $token',
              'X-Client': clientName,
              'ngrok-skip-browser-warning': 'true',
            },
          )
          .timeout(ApiConfig.timeout);
      return res.statusCode == 200 ? res.bodyBytes : null;
    } catch (_) {
      return null;
    }
  }

  Future<Json> _send(
    String method,
    String path, {
    Json? body,
    Map<String, String>? query,
  }) async {
    final uri = Uri.parse(
      '$_baseUrl$path',
    ).replace(queryParameters: (query == null || query.isEmpty) ? null : query);
    final request = http.Request(method, uri)
      ..headers.addAll({
        'Accept': 'application/json',
        if (body != null) 'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
        'X-Client': clientName,
        // Free ngrok links show a browser warning page unless asked not to.
        'ngrok-skip-browser-warning': 'true',
      });
    if (body != null) request.body = jsonEncode(body);

    final http.Response response;
    try {
      final streamed = await _client.send(request).timeout(ApiConfig.timeout);
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const ApiException(
        'The server is taking too long to respond. Please try again.',
      );
    } on http.ClientException {
      throw const ApiException(
        "Can't reach the server. Check your connection and try again.",
      );
    } catch (e) {
      // Anything else (bad TLS, malformed request…) must still surface as a
      // message on screen rather than a silent, stuck button.
      debugPrint('API $method $path failed: $e');
      throw const ApiException("Couldn't send the request. Please try again.");
    }

    Json json = const {};
    if (response.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Json) json = decoded;
      } on FormatException {
        // keep empty json
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) return json;

    final error = json['error'];
    final ex = ApiException(
      error is Map && error['message'] is String
          ? error['message'] as String
          : 'Something went wrong (${response.statusCode}).',
      statusCode: response.statusCode,
      code: error is Map ? error['code'] as String? : null,
      details: error is Map && error['details'] is Map<String, dynamic>
          ? error['details'] as Map<String, dynamic>
          : null,
    );
    // A rejected token mid-session means it expired or the account changed.
    if (ex.isUnauthorized && token != null && !path.startsWith('/api/auth/')) {
      onUnauthorized?.call();
    }
    throw ex;
  }
}
