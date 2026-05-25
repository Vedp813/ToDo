import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../theme.dart';

class AppHeader extends StatelessWidget {
  const AppHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final user = FirebaseAuth.instance.currentUser;
    String first = 'Guest';
    if (user != null) {
      final name = user.displayName ?? '';
      if (name.isNotEmpty)
        first = name.split(' ').first;
      else if ((user.email ?? '').isNotEmpty)
        first = (user.email ?? '').split('@').first;
    }

    return FutureBuilder<String?>(
      future: SharedPreferences.getInstance().then((prefs) {
        final raw = prefs.getString('auth_profile');
        if (raw == null || raw.isEmpty) return null;
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            final name = decoded['name'];
            if (name is String && name.isNotEmpty) return name;
          }
        } catch (_) {}
        return null;
      }),
      builder: (context, snapshot) {
        final backendName = snapshot.data;
        if (backendName != null && backendName.isNotEmpty) {
          first = backendName.split(' ').first;
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Hi $first !!!',
                  style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w700,
                    fontSize: AppTextSize.s22,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
