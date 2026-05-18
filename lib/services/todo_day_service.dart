import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

class TodoDayResponse {
  final DateTime date;
  final List<String> todo;
  final List<String> did;

  TodoDayResponse({required this.date, required this.todo, required this.did});

  factory TodoDayResponse.fromJson(Map<String, dynamic> json) {
    return TodoDayResponse(
      date: DateTime.parse(json['date'] as String),
      todo: List<String>.from(json['todo'] ?? const []),
      did: List<String>.from(json['did'] ?? const []),
    );
  }
}

class TodoUpdateResponse {
  final int currentStreak;
  final int maxStreak;
  final int perfectDays;

  TodoUpdateResponse({
    required this.currentStreak,
    required this.maxStreak,
    required this.perfectDays,
  });

  factory TodoUpdateResponse.fromJson(Map<String, dynamic> json) {
    return TodoUpdateResponse(
      currentStreak: (json['current_streak'] ?? 0) as int,
      maxStreak: (json['max_streak'] ?? 0) as int,
      perfectDays: (json['perfect_days'] ?? 0) as int,
    );
  }
}

class TodoDayService {
  Future<TodoDayResponse> fetchTodoDay(DateTime timestamp) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('bearer_token');
    if (token == null || token.isEmpty) {
      throw Exception('Missing bearer token');
    }

    final uri = Uri.parse('$apiBaseUrl/todo/todo_list');
    final payload = {'timestamp': timestamp.toIso8601String()};
    debugPrint('[TodoDayService] POST $uri payload=${jsonEncode(payload)}');
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(payload),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Failed to load todo list: ${response.statusCode} - ${response.body}');
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw Exception('Unexpected todo list response: ${response.body}');
      }
      return TodoDayResponse.fromJson(decoded);
    } catch (e) {
      throw Exception('Failed to parse todo list response: ${e.toString()} - body=${response.body}');
    }
  }

  Future<TodoUpdateResponse> updateTodoState({
    required DateTime date,
    required List<String> todo,
    required List<String> did,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('bearer_token');
    if (token == null || token.isEmpty) {
      throw Exception('Missing bearer token');
    }

    final uri = Uri.parse('$apiBaseUrl/todo/update_state');
    final payload = {
      'timestamp': date.toIso8601String(),
      'date': _formatDate(date),
      'state': {
        'todo': todo,
        'did': did,
      },
    };
    debugPrint('[TodoDayService] POST $uri payload=${jsonEncode(payload)}');
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(payload),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Failed to update todo state: ${response.statusCode} - ${response.body}');
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw Exception('Unexpected todo update response: ${response.body}');
      }
      return TodoUpdateResponse.fromJson(decoded);
    } catch (e) {
      throw Exception('Failed to parse todo update response: ${e.toString()} - body=${response.body}');
    }
  }

  String _formatDate(DateTime date) {
    final local = DateTime(date.year, date.month, date.day);
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }
}