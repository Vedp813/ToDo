import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/habit.dart';

class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  @override
  String toString() => message;
}

class AuthSession {
  final String accessToken;
  final String refreshToken;
  final UserProfile user;

  const AuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
  });

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
        accessToken: json['access_token'] as String,
        refreshToken: json['refresh_token'] as String,
        user: UserProfile.fromJson(json['user'] as Map<String, dynamic>),
      );
}

class SyncResult {
  final DateTime serverTime;
  final List<Habit> habits;
  final int mergedHabitsCount;
  final int mergedEntriesCount;

  const SyncResult({
    required this.serverTime,
    required this.habits,
    required this.mergedHabitsCount,
    required this.mergedEntriesCount,
  });
}

class ApiClient {
  String baseUrl;

  ApiClient({required this.baseUrl});

  Uri _uri(String path) {
    final cleanBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse('$cleanBase$path');
  }

  Map<String, String> _headers({String? token}) => {
        'Content-Type': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  dynamic _parseResponse(http.Response resp) {
    dynamic body;
    if (resp.body.isNotEmpty) {
      try {
        body = jsonDecode(resp.body);
      } catch (_) {
        body = resp.body;
      }
    }

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return body;
    }

    String msg = 'Request failed (${resp.statusCode})';
    if (body is Map && body['detail'] != null) {
      msg = body['detail'].toString();
    }
    throw ApiException(resp.statusCode, msg);
  }

  Future<bool> checkHealth() async {
    try {
      final rootBase = baseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '');
      final resp = await http
          .get(Uri.parse('$rootBase/health'))
          .timeout(const Duration(seconds: 30));
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<AuthSession> register({
    required String email,
    required String password,
    required String name,
  }) async {
    final resp = await http
        .post(
          _uri('/auth/register'),
          headers: _headers(),
          body: jsonEncode({
            'email': email.trim(),
            'password': password,
            'name': name.trim(),
          }),
        )
        .timeout(const Duration(seconds: 55));
    final data = _parseResponse(resp) as Map<String, dynamic>;
    return AuthSession.fromJson(data);
  }

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final resp = await http
        .post(
          _uri('/auth/login'),
          headers: _headers(),
          body: jsonEncode({
            'email': email.trim(),
            'password': password,
          }),
        )
        .timeout(const Duration(seconds: 55));
    final data = _parseResponse(resp) as Map<String, dynamic>;
    return AuthSession.fromJson(data);
  }

  Future<AuthSession> loginWithFirebase(String idToken) async {
    final resp = await http
        .post(
          _uri('/auth/firebase'),
          headers: _headers(),
          body: jsonEncode({'id_token': idToken}),
        )
        .timeout(const Duration(seconds: 55));
    final data = _parseResponse(resp) as Map<String, dynamic>;
    return AuthSession.fromJson(data);
  }

  Future<AuthSession> refresh(String refreshToken) async {
    final resp = await http
        .post(
          _uri('/auth/refresh'),
          headers: _headers(),
          body: jsonEncode({'refresh_token': refreshToken}),
        )
        .timeout(const Duration(seconds: 55));
    final data = _parseResponse(resp) as Map<String, dynamic>;
    return AuthSession.fromJson(data);
  }

  Future<SyncResult> sync({
    required String accessToken,
    required List<Habit> habits,
    DateTime? lastSyncedAt,
  }) async {
    final habitsPayload =
        habits.map((h) => h.toJson(includeEntries: false)).toList();
    final entriesPayload = <Map<String, dynamic>>[];
    for (final h in habits) {
      for (final e in h.entries.values) {
        entriesPayload.add(e.toJson());
      }
    }

    final resp = await http
        .post(
          _uri('/sync'),
          headers: _headers(token: accessToken),
          body: jsonEncode({
            'habits': habitsPayload,
            'entries': entriesPayload,
            if (lastSyncedAt != null)
              'last_synced_at': lastSyncedAt.toUtc().toIso8601String(),
          }),
        )
        .timeout(const Duration(seconds: 55));

    final data = _parseResponse(resp) as Map<String, dynamic>;
    final rawHabits = (data['habits'] as List?) ?? const [];
    final serverHabits = rawHabits
        .whereType<Map<String, dynamic>>()
        .map(Habit.fromJson)
        .toList();

    return SyncResult(
      serverTime: DateTime.parse(data['server_time'] as String).toUtc(),
      habits: serverHabits,
      mergedHabitsCount: (data['merged_habits_count'] as num?)?.toInt() ?? 0,
      mergedEntriesCount: (data['merged_entries_count'] as num?)?.toInt() ?? 0,
    );
  }
}
