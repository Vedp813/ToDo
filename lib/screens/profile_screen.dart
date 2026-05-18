import 'dart:convert';
import '../services/routine_service.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';
import 'login_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final colors = AppPalette.of(context);
    try {
      await FirebaseAuth.instance.signOut();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('bearer_token');
      await prefs.remove('auth_profile');
      if (context.mounted) {
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen()));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Logout failed', style: TextStyle(color: colors.text)),
            backgroundColor: colors.surface,
          ),
        );
      }
    }
  }

  Future<String> _resolveName() async {
    final user = FirebaseAuth.instance.currentUser;
    String fallback = 'Guest';
    if (user != null) {
      final name = user.displayName ?? '';
      if (name.isNotEmpty) {
        fallback = name;
      } else if ((user.email ?? '').isNotEmpty) {
        fallback = (user.email ?? '').split('@').first;
      }
    }

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('auth_profile');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final backendName = decoded['name'];
          if (backendName is String && backendName.isNotEmpty) {
            return backendName;
          }
        }
      } catch (_) {}
    }

    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);

    return FutureBuilder<String>(
      future: _resolveName(),
      builder: (context, snapshot) {
        final name = snapshot.data ?? 'Guest';
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          children: [
            Text(
              'Profile',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: colors.text),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.cardBorder),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: colors.accent.withOpacity(0.14),
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'G',
                      style: TextStyle(color: colors.accent, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      name,
                      style: TextStyle(fontSize: 16, color: colors.text, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _RoutineForm(),
            const SizedBox(height: 24),
            SizedBox(
              height: 46,
              child: OutlinedButton.icon(
                onPressed: () => _logout(context),
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Logout'),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RoutineForm extends StatefulWidget {
  @override
  State<_RoutineForm> createState() => _RoutineFormState();
}

class _RoutineFormState extends State<_RoutineForm> {
  final TextEditingController _controller = TextEditingController();
  final List<String> _activities = [];
  final List<String> _weekdays = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
  final Set<String> _selectedWeekdays = {};
  bool _loading = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _addActivity() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _activities.add(text);
      _controller.clear();
    });
  }

  // single-date option removed; only weekdays selection supported now

  Future<void> _submit() async {
    final colors = AppPalette.of(context);
    if (_activities.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Add at least one activity', style: TextStyle(color: colors.text)), backgroundColor: colors.surface));
      return;
    }
    if (_selectedWeekdays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Select one or more weekdays', style: TextStyle(color: colors.text)), backgroundColor: colors.surface));
      return;
    }

    setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('bearer_token');

      final List<String> weekdays = _selectedWeekdays.toList();
      final resp = await RoutineService().setRoutine(weekdays: weekdays, todo: _activities, token: token);
      final respBody = resp.body;

      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Routine saved', style: TextStyle(color: colors.text)), backgroundColor: colors.surface));
        setState(() {
          _activities.clear();
          _selectedWeekdays.clear();
        });
      } else {
        String message = 'Error ${resp.statusCode}';
        try {
          final parsed = jsonDecode(respBody);
          if (parsed is Map && parsed['detail'] != null) message = parsed['detail'].toString();
        } catch (_) {}
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message, style: TextStyle(color: colors.text)), backgroundColor: colors.surface));
      }
    } catch (e) {
      final colors = AppPalette.of(context);
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Network error', style: TextStyle(color: colors.text)), backgroundColor: colors.surface));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: colors.cardBorder)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Add Routine', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: colors.text)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  style: TextStyle(color: colors.text),
                  cursorColor: colors.accent,
                  decoration: InputDecoration(isDense: true, hintText: 'Activity name (e.g. gym)', hintStyle: TextStyle(color: colors.muted)),
                  onSubmitted: (_) => _addActivity(),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 46,
                child: OutlinedButton(
                  onPressed: _addActivity,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: colors.cardBorder),
                    foregroundColor: colors.text,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('Add'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _activities.map((a) => Chip(label: Text(a), onDeleted: () => setState(() => _activities.remove(a)))).toList(),
          ),
          const Divider(height: 20),
          Text('Repeat on', style: TextStyle(fontSize: 12, color: colors.muted, letterSpacing: 0.6)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: _weekdays.map((d) {
              final label = d.substring(0, 3).toUpperCase();
              final selected = _selectedWeekdays.contains(d);
              return FilterChip(
                label: Text(label, style: TextStyle(color: selected ? colors.accent : colors.muted)),
                selected: selected,
                selectedColor: colors.accent.withOpacity(0.12),
                backgroundColor: selected ? colors.accent.withOpacity(0.12) : colors.inputFill,
                checkmarkColor: colors.accent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: selected ? colors.accent.withOpacity(0.22) : colors.cardBorder)),
                onSelected: (v) => setState(() => v ? _selectedWeekdays.add(d) : _selectedWeekdays.remove(d)),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton.icon(
              onPressed: _loading ? null : _submit,
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: colors.cardBorder),
                foregroundColor: colors.text,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: _loading ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save, size: 18),
              label: const Text('Save Routine'),
            ),
          ),
        ],
      ),
    );
  }
}
