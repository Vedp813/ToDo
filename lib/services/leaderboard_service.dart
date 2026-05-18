import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

class LeaderboardEntry {
  final String name;
  final int score;

  const LeaderboardEntry({required this.name, required this.score});

  factory LeaderboardEntry.fromJson(Map<String, dynamic> json, String scoreKey) {
    return LeaderboardEntry(
      name: (json['name'] ?? '') as String,
      score: ((json[scoreKey] as num?)?.toInt() ?? 0),
    );
  }
}

class LeaderboardSection {
  final List<LeaderboardEntry> top10;
  final int myRank;

  const LeaderboardSection({required this.top10, required this.myRank});

  factory LeaderboardSection.fromJson(Map<String, dynamic> json, String scoreKey) {
    final rawTop10 = json['top_10'];
    final entries = <LeaderboardEntry>[];

    if (rawTop10 is List) {
      for (final item in rawTop10) {
        if (item is Map<String, dynamic>) {
          entries.add(LeaderboardEntry.fromJson(item, scoreKey));
        }
      }
    }

    return LeaderboardSection(
      top10: entries,
      myRank: ((json['my_rank'] as num?)?.toInt() ?? 0),
    );
  }
}

class LeaderboardResponse {
  final LeaderboardSection perfectDays;
  final LeaderboardSection maxStreak;
  final LeaderboardSection currentStreak;

  const LeaderboardResponse({
    required this.perfectDays,
    required this.maxStreak,
    required this.currentStreak,
  });

  factory LeaderboardResponse.fromJson(Map<String, dynamic> json) {
    final perfectDaysJson = json['perfect_days'];
    final maxStreakJson = json['max_streak'];
    final currentStreakJson = json['current_streak'];

    return LeaderboardResponse(
      perfectDays: perfectDaysJson is Map<String, dynamic>
          ? LeaderboardSection.fromJson(perfectDaysJson, 'perfect_days')
          : const LeaderboardSection(top10: [], myRank: 0),
      maxStreak: maxStreakJson is Map<String, dynamic>
          ? LeaderboardSection.fromJson(maxStreakJson, 'max_streak')
          : const LeaderboardSection(top10: [], myRank: 0),
      currentStreak: currentStreakJson is Map<String, dynamic>
          ? LeaderboardSection.fromJson(currentStreakJson, 'current_streak')
          : const LeaderboardSection(top10: [], myRank: 0),
    );
  }
}

class LeaderboardService {
  Future<LeaderboardResponse> fetchLeaderboard() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('bearer_token');
    if (token == null || token.isEmpty) {
      throw Exception('Missing bearer token');
    }

    final uri = Uri.parse('$apiBaseUrl/leaderboard');
    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Failed to load leaderboard: ${response.statusCode}');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Unexpected leaderboard response');
    }

    return LeaderboardResponse.fromJson(decoded);
  }
}