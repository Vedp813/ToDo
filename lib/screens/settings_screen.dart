import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../services/notification_service.dart';
import '../state/habit_store.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_canvas.dart';
import '../widgets/habit_icon.dart';
import '../widgets/theme_picker_sheet.dart';
import '../widgets/widget_guide_sheet.dart';
import 'auth_screen.dart';
import 'habit_detail_sheet.dart';

/// Clean, calm Settings screen:
/// 1) Responsive Atmosphere Swatches & Week Start
/// 2) Smart On-Device Exact Reminders & Compassionate Rest Mode
/// 3) Full-Width Live Home Screen Widget Preview & 1-Tap Setup
/// 4) Archived Habits, 1-Tap Competitor Import (HabitKit/Loop/To-Done), Privacy & Account Lifecycle
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _pickDigestTime(BuildContext context, HabitStore store) async {
    final parts = store.smartDigestTime.split(':');
    final initial = TimeOfDay(
      hour: parts.length == 2 ? (int.tryParse(parts[0]) ?? 20) : 20,
      minute: parts.length == 2 ? (int.tryParse(parts[1]) ?? 0) : 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      final formatted =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      await store.setSmartDigestTime(formatted);
    }
  }

  Future<void> _exportLocalBackup(BuildContext context, HabitStore store) async {
    final json = store.exportBackupJson();
    await Clipboard.setData(ClipboardData(text: json));
    HapticFeedback.lightImpact();

    if (!kIsWeb) {
      try {
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/todone_backup.json');
        await file.writeAsString(json, flush: true);
        if (context.mounted) {
          final box = context.findRenderObject() as RenderBox?;
          final origin = box != null
              ? box.localToGlobal(Offset.zero) & box.size
              : const Rect.fromLTWH(0, 0, 100, 100);
          await SharePlus.instance.share(
            ShareParams(
              files: [XFile(file.path, mimeType: 'application/json')],
              subject: 'To-Done Local Backup',
              sharePositionOrigin: origin,
            ),
          );
          return;
        }
      } catch (_) {}
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Backup JSON copied to clipboard — save it anywhere safe!',
          ),
        ),
      );
    }
  }

  Future<void> _showImportBackupDialog(
    BuildContext context,
    HabitStore store,
  ) async {
    final imported = await showDialog<int>(
      context: context,
      builder: (_) => _ImportBackupDialog(store: store),
    );

    if (imported != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Restored $imported ${imported == 1 ? 'habit' : 'habits'} from backup!',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    HabitStore store,
  ) async {
    final palette = HabitPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.bgMiddle,
        title: Text(
          'Delete Cloud Account?',
          style: TextStyle(
            color: palette.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'This permanently deletes your cloud account and synced server data immediately. Your offline habits on this device remain safe unless you uninstall.',
          style: TextStyle(color: palette.textSecondary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: palette.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete Forever'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      try {
        await store.deleteCloudAccount();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Cloud account permanently deleted.'),
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not delete account: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = HabitStoreScope.of(context);
    final p = HabitPalette.of(context);
    final archived = store.archivedHabits;
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

    return AmbientCanvas(
      seed: 6,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              key: const ValueKey('settings_list'),
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 136),
              children: [
                Text(
                  'Settings',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Atmosphere, exact reminders, rest mode & widget',
                  style: TextStyle(
                    color: p.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 18),

                // 1. Atmosphere & Display
                _SettingsGroup(
                  title: 'Atmosphere & Appearance',
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Theme Swatches',
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ThemePresetSwatchStrip(store: store),
                          const SizedBox(height: 16),
                          Text(
                            'Week Starts On',
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              _OptionPill(
                                label: 'Monday',
                                selected: store.weekStartDay == 1,
                                onTap: () => store.setWeekStartDay(1),
                              ),
                              const SizedBox(width: 8),
                              _OptionPill(
                                label: 'Sunday',
                                selected: store.weekStartDay == 7,
                                onTap: () => store.setWeekStartDay(7),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // 2. Archived Habits
                if (archived.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _SettingsGroup(
                    title: 'Archived Habits (${archived.length})',
                    children: archived.map((h) {
                      return ListTile(
                        leading: HabitIconGlyph.forHabit(h, size: 22),
                        title: Text(
                          h.name,
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          'Best streak: ${h.bestStreak()}d',
                          style: TextStyle(color: p.textMuted, fontSize: 12),
                        ),
                        trailing: TextButton(
                          onPressed: () => store.toggleArchive(h.id),
                          child: const Text('Restore'),
                        ),
                        onTap: () => showHabitDetailSheet(context, h.id),
                      );
                    }).toList(),
                  ),
                ],

                const SizedBox(height: 18),

                // 3. Smart On-Device Exact Reminders & Compassionate Rest Mode
                _SettingsGroup(
                  title: 'Smart Local Reminders & Streaks',
                  children: [
                    SwitchListTile.adaptive(
                      secondary: Icon(
                        Icons.auto_awesome_rounded,
                        color: p.accent,
                      ),
                      activeTrackColor: p.accent,
                      title: Text(
                        'Smart Daily Coach',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'Celebrates active streaks & gently rescues neglected habits',
                        style: TextStyle(color: p.textMuted, fontSize: 12),
                      ),
                      value: store.smartDigestEnabled,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        store.setSmartDigestEnabled(v);
                      },
                    ),
                    if (store.smartDigestEnabled) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.schedule_rounded,
                          color: p.textSecondary,
                        ),
                        title: Text(
                          'Daily Coach Time',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          onPressed: () => _pickDigestTime(context, store),
                          child: Text(
                            store.smartDigestTime,
                            style: TextStyle(
                              color: p.accent,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (isAndroid) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.alarm_on_rounded,
                          color: p.accent,
                        ),
                        title: Text(
                          'Enable Exact Reminder Timing',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          'Zero-drift alarms at your exact minute (Android 14+)',
                          style: TextStyle(color: p.textMuted, fontSize: 12),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                        ),
                        onTap: () async {
                          final granted = await NotificationService.instance
                              .requestExactAlarmsPermission();
                          store.refreshReminders();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  granted
                                      ? 'Exact zero-drift reminder timing is active!'
                                      : 'Enable Alarms & Reminders in system settings for exact timing.',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        Icons.bedtime_outlined,
                        color: store.isGlobalRestModeActive
                            ? p.warning
                            : p.textSecondary,
                      ),
                      title: Text(
                        store.isGlobalRestModeActive
                            ? 'Rest Mode Active (Until ${store.globalPausedUntil})'
                            : 'Pause / Rest Mode (Sick or Travel)',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        store.isGlobalRestModeActive
                            ? 'Streaks are safely frozen while you rest'
                            : 'Protect all streaks for 3 or 7 days without guilt',
                        style: TextStyle(color: p.textMuted, fontSize: 12),
                      ),
                      trailing: store.isGlobalRestModeActive
                          ? TextButton(
                              onPressed: () =>
                                  store.setGlobalRestMode(days: 0),
                              child: const Text('Resume'),
                            )
                          : PopupMenuButton<int>(
                              tooltip: 'Pause streaks',
                              onSelected: (days) =>
                                  store.setGlobalRestMode(days: days),
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 3,
                                  child: Text('Pause 3 Days'),
                                ),
                                PopupMenuItem(
                                  value: 7,
                                  child: Text('Pause 7 Days'),
                                ),
                                PopupMenuItem(
                                  value: 14,
                                  child: Text('Pause 14 Days'),
                                ),
                              ],
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                child: Text(
                                  'Pause',
                                  style: TextStyle(
                                    color: p.accent,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        Icons.notifications_active_outlined,
                        color: p.accent,
                      ),
                      title: Text(
                        'Test Daily Reminder',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'Preview a personalized local nudge right now',
                        style: TextStyle(color: p.textMuted, fontSize: 12),
                      ),
                      trailing: Icon(
                        Icons.send_rounded,
                        size: 18,
                        color: p.accent,
                      ),
                      onTap: () async {
                        final result = await NotificationService.instance
                            .sendTestNotification(
                          habits: store.allActiveHabits,
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                result.granted
                                    ? 'Sent: "${result.preview.title}" — ${result.preview.body}'
                                    : 'Preview: "${result.preview.title}" (Enable notifications in device Settings)',
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // 4. Full-Width Home Screen Widget Section
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    'HOME SCREEN WIDGET',
                    style: TextStyle(
                      color: p.accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
                HabitWidgetPreviewCard(store: store),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: double.infinity,
                    minHeight: 48,
                  ),
                  child: FilledButton.icon(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      showWidgetGuideSheet(context, store);
                    },
                    icon: const Icon(Icons.widgets_rounded, size: 18),
                    label: const Text(
                      'Add Widget to Home Screen',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: p.onAccent,
                      padding: const EdgeInsets.symmetric(
                        vertical: 13,
                        horizontal: 16,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 22),

                // 5. Data, Competitor Import, Privacy & Cloud Sync
                _SettingsGroup(
                  title: 'Data & Backup',
                  children: [
                    ListTile(
                      leading: Icon(Icons.download_rounded, color: p.accent),
                      title: Text(
                        'Export Local Backup',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'Save or share a portable JSON file of all tile history',
                        style: TextStyle(color: p.textMuted, fontSize: 12),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                      ),
                      onTap: () => _exportLocalBackup(context, store),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(Icons.upload_rounded, color: p.success),
                      title: Text(
                        'Import Local Backup',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '1-tap import: To-Done JSON, HabitKit JSON, or Loop CSV',
                        style: TextStyle(color: p.textMuted, fontSize: 12),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                      ),
                      onTap: () => _showImportBackupDialog(context, store),
                    ),
                    const Divider(height: 1),
                    if (store.isSignedIn) ...[
                      ListTile(
                        leading: CircleAvatar(
                          radius: 17,
                          backgroundColor: p.accentSoft,
                          child: Text(
                            store.user!.name.isNotEmpty
                                ? store.user!.name[0].toUpperCase()
                                : 'T',
                            style: TextStyle(
                              color: p.accent,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        title: Text(
                          store.user!.name,
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          store.lastSyncedAt != null
                              ? '${store.user!.email} · Synced ${DateFormat('MMM d, HH:mm').format(store.lastSyncedAt!.toLocal())}'
                              : store.user!.email,
                          style: TextStyle(color: p.textMuted, fontSize: 12),
                        ),
                        trailing: IconButton(
                          tooltip: 'Sync Now',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: () async {
                            try {
                              await store.syncNow();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('All habits synced!'),
                                  ),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Sync failed: $e')),
                                );
                              }
                            }
                          },
                          icon: Icon(Icons.sync_rounded, color: p.success),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.logout_rounded,
                          color: p.textSecondary,
                        ),
                        title: Text(
                          'Sign Out',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onTap: () => store.signOut(),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.delete_forever_rounded,
                          color: p.danger,
                        ),
                        title: Text(
                          'Delete Cloud Account',
                          style: TextStyle(
                            color: p.danger,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          'Permanently erase cloud account & server data',
                          style: TextStyle(color: p.textMuted, fontSize: 12),
                        ),
                        onTap: () => _confirmDeleteAccount(context, store),
                      ),
                    ] else
                      ListTile(
                        leading: Icon(
                          Icons.cloud_outlined,
                          color: p.textSecondary,
                        ),
                        title: Text(
                          'Sign In / Create Account',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          'Optional delta cloud sync across multiple phones',
                          style: TextStyle(color: p.textMuted, fontSize: 12),
                        ),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                const AuthScreen(initialRegister: true),
                          ),
                        ),
                      ),
                    const Divider(height: 1),
                    SwitchListTile.adaptive(
                      secondary: Icon(
                        Icons.privacy_tip_outlined,
                        color: p.textSecondary,
                      ),
                      activeTrackColor: p.accent,
                      title: Text(
                        'Share Anonymous Diagnostics',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        'Off by default · Zero telemetry leaves your device without opt-in',
                        style: TextStyle(color: p.textMuted, fontSize: 12),
                      ),
                      value: store.analyticsOptIn,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        store.setAnalyticsOptIn(v);
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 22),
                Center(
                  child: Text(
                    'To-Done · v2.0 · Offline-First & Private by Default',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SettingsGroup({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              color: palette.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: palette.border),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Column(children: children),
          ),
        ),
      ],
    );
  }
}

class _OptionPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _OptionPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? palette.accentSoft
                : palette.cardElevated.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? palette.accent : palette.border,
              width: selected ? 1.4 : 1.0,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? palette.accent : palette.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _ImportBackupDialog extends StatefulWidget {
  final HabitStore store;

  const _ImportBackupDialog({required this.store});

  @override
  State<_ImportBackupDialog> createState() => _ImportBackupDialogState();
}

class _ImportBackupDialogState extends State<_ImportBackupDialog> {
  final TextEditingController _ctrl = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    try {
      final count = await widget.store.importBackupJson(_ctrl.text.trim());
      if (mounted) Navigator.of(context).pop(count);
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorText =
              'Unrecognized format. Paste To-Done JSON, HabitKit JSON, or Loop CSV.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return AlertDialog(
      backgroundColor: palette.bgMiddle,
      title: Text(
        'Restore Local Backup',
        style: TextStyle(
          color: palette.textPrimary,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Auto-detects To-Done JSON, HabitKit JSON exports, and Loop Habit Tracker CSV — merging duplicates automatically.',
            style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            maxLines: 5,
            minLines: 3,
            onChanged: (_) {
              if (_errorText != null) setState(() => _errorText = null);
            },
            decoration: InputDecoration(
              hintText: '{"app": "To-Done", "habits": [...]} or Loop CSV',
              errorText: _errorText,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _restore,
          child: const Text('Restore'),
        ),
      ],
    );
  }
}
