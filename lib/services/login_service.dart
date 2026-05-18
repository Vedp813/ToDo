import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';

class AuthLoginResponse {
  final String uid;
  final String name;
  final int maxStreak;
  final int perfectDays;
  final int currentStreak;
  final Map<String, List<String>> todos;

  AuthLoginResponse({
    required this.uid,
    required this.name,
    required this.maxStreak,
    required this.perfectDays,
    required this.currentStreak,
    required this.todos,
  });

  factory AuthLoginResponse.fromJson(Map<String, dynamic> json) {
    final rawTodos = json['todos'];
    final todos = <String, List<String>>{};
    if (rawTodos is Map<String, dynamic>) {
      rawTodos.forEach((key, value) {
        todos[key] = List<String>.from(value ?? const []);
      });
    }

    return AuthLoginResponse(
      uid: (json['uid'] ?? '') as String,
      name: (json['name'] ?? '') as String,
      maxStreak: (json['max_streak'] ?? 0) as int,
      perfectDays: (json['perfect_days'] ?? 0) as int,
      currentStreak: (json['current_streak'] ?? 0) as int,
      todos: todos,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'name': name,
      'max_streak': maxStreak,
      'perfect_days': perfectDays,
      'current_streak': currentStreak,
      'todos': todos,
    };
  }
}

class ApiService {
  /// Sends the Firebase ID token to the backend login endpoint.
  /// Returns the parsed backend auth payload on successful (2xx) response.
  static Future<AuthLoginResponse> loginWithFirebaseToken(String idToken) async {
    final uri = Uri.parse('$apiBaseUrl/auth/login');
    final resp = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $idToken',
      },
      body: jsonEncode({}),
    );

    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('Backend login failed: ${resp.statusCode}');
    }

    final decoded = jsonDecode(resp.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Unexpected backend login response');
    }

    return AuthLoginResponse.fromJson(decoded);
  }
}