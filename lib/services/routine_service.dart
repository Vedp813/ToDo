import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';

class RoutineService {
  final String baseUrl;

  RoutineService({this.baseUrl = apiBaseUrl});

  /// Sets a routine. Provide either [weekdays] or [date] (YYYY-MM-DD).
  Future<http.Response> setRoutine({List<String>? weekdays, String? date, required List<String> todo, String? token}) async {
    final uri = Uri.parse('$baseUrl/routine/set');
    final headers = {'Content-Type': 'application/json'};
    if (token != null && token.isNotEmpty) headers['Authorization'] = 'Bearer $token';

    final Map<String, dynamic> body = {};
    if (date != null) {
      body['date'] = date;
    } else if (weekdays != null) {
      body['weekdays'] = weekdays;
    }
    body['todo'] = todo;

    return await http.post(uri, headers: headers, body: jsonEncode(body));
  }
}
