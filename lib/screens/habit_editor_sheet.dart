import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/habit.dart';
import '../services/health_connect_service.dart';
import '../state/habit_store.dart';
import '../theme/app_theme.dart';
import '../theme/habit_catalog.dart';
import '../widgets/habit_icon.dart';

/// Streamlined, accessible Habit Editor using progressive disclosure:
/// - Zero keyboard-ambush focus management around TimePicker & accordion toggles
/// - Smooth auto-scroll when expanding Icon, Emoji, Schedule & Notes
/// - 1.0x–2.0x font-scale resilient 2×2 Goal Style grid & >=48×48dp Color swatches
/// - Inline field validation & optional Android Health Connect metric linking
Future<void> showHabitEditorSheet(BuildContext context, {Habit? existing}) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _HabitEditorSheet(existing: existing),
  );
}

class _HabitEditorSheet extends StatefulWidget {
  final Habit? existing;

  const _HabitEditorSheet({this.existing});

  @override
  State<_HabitEditorSheet> createState() => _HabitEditorSheetState();
}

class _HabitEditorSheetState extends State<_HabitEditorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _targetCtrl;
  late final TextEditingController _unitCtrl;
  final GlobalKey _moreOptionsKey = GlobalKey();

  late HabitMode _mode;
  late TrackingType _trackingType;
  late FrequencyType _frequencyType;
  late int _frequencyTarget;
  late Set<int> _frequencyDays;
  late String _category;
  late String _colorHex;
  late String _iconKey;
  late bool _showEmojiTab;
  late bool _showMoreOptions;
  String? _reminderTime;
  String? _healthMetric;

  String? _nameError;
  String? _targetError;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _targetCtrl = TextEditingController(
      text: e != null ? e.formattedValue(e.targetValue) : '1',
    );
    _unitCtrl = TextEditingController(text: e?.unit ?? '');

    _mode = e?.habitMode ?? HabitMode.build;
    _trackingType = e?.trackingType ?? TrackingType.boolean;
    _frequencyType = e?.frequencyType ?? FrequencyType.daily;
    _frequencyTarget = e?.frequencyTarget ?? 5;
    _frequencyDays =
        Set<int>.from(e?.frequencyDays ?? const [1, 2, 3, 4, 5, 6, 7]);
    _category = e?.category ?? 'General';
    _colorHex = e?.colorHex ?? HabitCatalog.colors.first.hex;
    _iconKey = e?.icon ?? HabitCatalog.icons.first.key;
    _showEmojiTab = _iconKey.startsWith('emoji:');
    _showMoreOptions = _isEdit;
    _reminderTime = e?.reminderTime;
    _healthMetric = e?.healthMetric;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _targetCtrl.dispose();
    _unitCtrl.dispose();
    super.dispose();
  }

  void _unfocusInputs() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  void _toggleMoreOptions({bool? forceValue}) {
    _unfocusInputs();
    HapticFeedback.selectionClick();
    final next = forceValue ?? !_showMoreOptions;
    setState(() => _showMoreOptions = next);
    if (next) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _moreOptionsKey.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: 0.08,
          );
        }
      });
    }
  }

  Future<void> _pickReminderTime() async {
    _unfocusInputs();
    TimeOfDay initial = const TimeOfDay(hour: 9, minute: 0);
    if (_reminderTime != null && _reminderTime!.contains(':')) {
      final parts = _reminderTime!.split(':');
      final h = int.tryParse(parts[0]) ?? 9;
      final m = int.tryParse(parts[1]) ?? 0;
      initial = TimeOfDay(hour: h, minute: m);
    }
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (!mounted) return;
    _unfocusInputs();
    if (picked != null) {
      setState(() {
        _reminderTime =
            '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      });
    }
  }

  List<HabitColorOption> _displayedColors() {
    // Show 12 balanced colors (including all 8 primary swatches) + current custom if outside top 12.
    final base = HabitCatalog.colors.take(12).toList();
    final upper = _colorHex.toUpperCase();
    if (!base.any((c) => c.hex.toUpperCase() == upper)) {
      for (final c in HabitCatalog.colors) {
        if (c.hex.toUpperCase() == upper) {
          base.add(c);
          break;
        }
      }
    }
    return base;
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final isQuit = _mode == HabitMode.quit;
    final tracking = isQuit ? TrackingType.boolean : _trackingType;
    final needsNumericTarget = !isQuit && tracking != TrackingType.boolean;

    String? nameErr;
    String? targetErr;
    if (name.isEmpty) {
      nameErr = 'Give your habit a name first';
    }

    double target = 1.0;
    if (needsNumericTarget) {
      final parsed = double.tryParse(_targetCtrl.text.trim());
      if (parsed == null || parsed <= 0) {
        targetErr = 'Enter a target greater than 0';
      } else {
        target = parsed;
      }
    }

    if (nameErr != null || targetErr != null) {
      HapticFeedback.lightImpact();
      setState(() {
        _nameError = nameErr;
        _targetError = targetErr;
      });
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text(nameErr ?? targetErr!)),
        );
      return;
    }

    final store = HabitStoreScope.of(context);
    final sortedDays = _frequencyDays.toList()..sort();
    final effectiveHealthMetric = needsNumericTarget ? _healthMetric : null;
    HapticFeedback.mediumImpact();

    if (_isEdit) {
      await store.updateHabit(
        widget.existing!.copyWith(
          name: name,
          description: _descCtrl.text.trim(),
          icon: _iconKey,
          colorHex: _colorHex,
          trackingType: tracking,
          habitMode: _mode,
          targetValue: target,
          unit: isQuit || tracking == TrackingType.boolean
              ? ''
              : _unitCtrl.text.trim(),
          frequencyType: _frequencyType,
          frequencyTarget: _frequencyTarget,
          frequencyDays:
              sortedDays.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : sortedDays,
          category: _category,
          reminderTime: _reminderTime,
          clearReminder: _reminderTime == null,
          healthMetric: effectiveHealthMetric,
          clearHealthMetric: effectiveHealthMetric == null,
        ),
      );
    } else {
      await store.createHabit(
        name: name,
        description: _descCtrl.text.trim(),
        icon: _iconKey,
        colorHex: _colorHex,
        trackingType: tracking,
        habitMode: _mode,
        targetValue: target,
        unit: isQuit || tracking == TrackingType.boolean
            ? ''
            : _unitCtrl.text.trim(),
        frequencyType: _frequencyType,
        frequencyTarget: _frequencyTarget,
        frequencyDays:
            sortedDays.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : sortedDays,
        category: _category,
        reminderTime: _reminderTime,
        healthMetric: effectiveHealthMetric,
      );
    }

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = HabitPalette.of(context);
    final accent = HabitCatalog.parseColor(_colorHex);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final colors = _displayedColors();
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      expand: false,
      builder: (context, scrollCtrl) {
        return Container(
          decoration: BoxDecoration(
            color: p.bgMiddle,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(color: p.border),
          ),
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Column(
            children: [
              // Clean drag handle + header
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 14, 6),
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: p.textMuted.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _isEdit ? 'Edit Habit' : 'New Habit',
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Icon(
                            Icons.close_rounded,
                            color: p.textMuted,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  key: const ValueKey('habit_editor_list'),
                  controller: scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
                  children: [
                    // 1. Live Preview Card (tapping the icon opens & scrolls to Icon/Emoji picker!)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: p.card,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: accent.withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        children: [
                          Semantics(
                            button: true,
                            label: 'Choose icon or emoji',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _toggleMoreOptions(forceValue: true),
                              child: SizedBox(
                                width: 48,
                                height: 48,
                                child: Center(
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Center(
                                      child: HabitIconGlyph(
                                        iconKey: _iconKey,
                                        color: accent,
                                        size: 23,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _nameCtrl.text.trim().isEmpty
                                      ? 'Your Habit Name'
                                      : _nameCtrl.text.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  _descCtrl.text.trim().isEmpty
                                      ? (_mode == HabitMode.quit
                                          ? 'Quit mode · Live clean timer'
                                          : '1-tap daily check-in')
                                      : _descCtrl.text.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            children: [0.0, 0.4, 1.0, 1.0].map((v) {
                              return Container(
                                width: 13,
                                height: 13,
                                margin: const EdgeInsets.only(left: 3.5),
                                decoration: BoxDecoration(
                                  color: v == 0
                                      ? p.tileEmpty
                                      : accent.withValues(alpha: v),
                                  borderRadius: BorderRadius.circular(3.5),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // 2. Habit Name with inline validation
                    const _SectionLabel('Habit Name'),
                    const SizedBox(height: 8),
                    TextField(
                      key: const ValueKey('habit_name_field'),
                      controller: _nameCtrl,
                      autofocus: false,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) {
                        setState(() {
                          if (_nameError != null &&
                              _nameCtrl.text.trim().isNotEmpty) {
                            _nameError = null;
                          }
                        });
                      },
                      decoration: InputDecoration(
                        hintText: _mode == HabitMode.quit
                            ? 'e.g. No Late Scrolling, No Sugar'
                            : 'e.g. Morning Walk, Read 15 mins',
                        errorText: _nameError,
                      ),
                    ),

                    const SizedBox(height: 18),

                    // 3. Unclipped Responsive Color Grid (>= 48x48dp accessible hit targets)
                    const _SectionLabel('Color'),
                    const SizedBox(height: 8),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cols =
                            (constraints.maxWidth / 52.0).floor().clamp(4, 8);
                        const gap = 4.0;
                        final cellWidth =
                            (constraints.maxWidth - (cols - 1) * gap) / cols;
                        return Wrap(
                          spacing: gap,
                          runSpacing: 4,
                          children: colors.map((c) {
                            final selected =
                                _colorHex.toUpperCase() == c.hex.toUpperCase();
                            return Semantics(
                              button: true,
                              selected: selected,
                              label: '${c.name} color',
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  _unfocusInputs();
                                  HapticFeedback.selectionClick();
                                  setState(() => _colorHex = c.hex);
                                },
                                child: SizedBox(
                                  width: cellWidth,
                                  height: 48,
                                  child: Center(
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 150),
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: c.color,
                                        shape: BoxShape.circle,
                                        border: selected
                                            ? Border.all(
                                                color: p.textPrimary,
                                                width: 2.5,
                                              )
                                            : null,
                                      ),
                                      child: selected
                                          ? const Icon(
                                              Icons.check_rounded,
                                              color: Colors.white,
                                              size: 18,
                                            )
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),

                    const SizedBox(height: 18),

                    // 4. 2x2 Responsive Goal Style Grid (100% unclipped at 1.0x–2.0x font scale!)
                    const _SectionLabel('Goal Style'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _GoalStyleCard(
                            label: 'Yes / No',
                            icon: Icons.check_circle_outline_rounded,
                            selected: _mode == HabitMode.build &&
                                _trackingType == TrackingType.boolean,
                            accent: accent,
                            onTap: () {
                              _unfocusInputs();
                              setState(() {
                                _mode = HabitMode.build;
                                _trackingType = TrackingType.boolean;
                                _targetCtrl.text = '1';
                                _targetError = null;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _GoalStyleCard(
                            label: 'Count',
                            icon: Icons.exposure_plus_1_rounded,
                            selected: _mode == HabitMode.build &&
                                _trackingType == TrackingType.count,
                            accent: accent,
                            onTap: () {
                              _unfocusInputs();
                              setState(() {
                                _mode = HabitMode.build;
                                _trackingType = TrackingType.count;
                                if (_targetCtrl.text == '1') {
                                  _targetCtrl.text = '8';
                                }
                                if (_unitCtrl.text.isEmpty) {
                                  _unitCtrl.text = 'times';
                                }
                                _targetError = null;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _GoalStyleCard(
                            label: 'Measurement',
                            icon: Icons.straighten_rounded,
                            selected: _mode == HabitMode.build &&
                                _trackingType == TrackingType.measurement,
                            accent: accent,
                            onTap: () {
                              _unfocusInputs();
                              setState(() {
                                _mode = HabitMode.build;
                                _trackingType = TrackingType.measurement;
                                if (_targetCtrl.text == '1') {
                                  _targetCtrl.text = '5';
                                }
                                if (_unitCtrl.text.isEmpty) {
                                  _unitCtrl.text = 'km';
                                }
                                _targetError = null;
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _GoalStyleCard(
                            label: 'Quit Bad Habit',
                            icon: Icons.shield_outlined,
                            selected: _mode == HabitMode.quit,
                            accent: accent,
                            onTap: () {
                              _unfocusInputs();
                              setState(() {
                                _mode = HabitMode.quit;
                                _trackingType = TrackingType.boolean;
                                if (_category == 'General') _category = 'Quit';
                                _targetError = null;
                              });
                            },
                          ),
                        ),
                      ],
                    ),

                    if (_mode == HabitMode.build &&
                        _trackingType != TrackingType.boolean) ...[
                      const SizedBox(height: 16),
                      if (textScale > 1.35) ...[
                        TextField(
                          controller: _targetCtrl,
                          autofocus: false,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) {
                            if (_targetError != null) {
                              setState(() => _targetError = null);
                            }
                          },
                          decoration: InputDecoration(
                            labelText: 'Daily Target',
                            hintText: '8',
                            errorText: _targetError,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _unitCtrl,
                          autofocus: false,
                          decoration: const InputDecoration(
                            labelText: 'Unit',
                            hintText: 'glasses, km, mins',
                          ),
                        ),
                      ] else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _targetCtrl,
                                autofocus: false,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                onChanged: (_) {
                                  if (_targetError != null) {
                                    setState(() => _targetError = null);
                                  }
                                },
                                decoration: InputDecoration(
                                  labelText: 'Daily Target',
                                  hintText: '8',
                                  errorText: _targetError,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _unitCtrl,
                                autofocus: false,
                                decoration: const InputDecoration(
                                  labelText: 'Unit',
                                  hintText: 'glasses, km, mins',
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],

                    const SizedBox(height: 18),

                    // 5. Smart Local Exact Reminder
                    const _SectionLabel('Daily Reminder'),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: p.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.notifications_active_outlined,
                            color: accent,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _reminderTime != null
                                      ? 'Remind at $_reminderTime'
                                      : 'No reminder',
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  'Exact on-device nudge · auto-cancels once done',
                                  style: TextStyle(
                                    color: p.textMuted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_reminderTime != null)
                            IconButton(
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              onPressed: () {
                                _unfocusInputs();
                                setState(() => _reminderTime = null);
                              },
                              icon: Icon(
                                Icons.close_rounded,
                                color: p.textMuted,
                                size: 18,
                              ),
                              tooltip: 'Clear reminder',
                            ),
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: _pickReminderTime,
                            child: Text(
                              _reminderTime != null ? 'Change' : 'Set Time',
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // 6. Progressive Disclosure: Expandable "Icon, Emoji, Schedule & Notes"
                    Semantics(
                      button: true,
                      expanded: _showMoreOptions,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _toggleMoreOptions,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 50),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: p.card,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: p.border),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.tune_rounded,
                                size: 18,
                                color: p.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Icon, Emoji, Schedule & Notes',
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Icon(
                                _showMoreOptions
                                    ? Icons.expand_less_rounded
                                    : Icons.expand_more_rounded,
                                color: p.textMuted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    if (_showMoreOptions)
                      Column(
                        key: _moreOptionsKey,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 16),

                          // Optional Motivation / Urge-Rescue Cue
                          const _SectionLabel('Motivation Note'),
                          const SizedBox(height: 8),
                          TextField(
                            key: const ValueKey('habit_motivation_field'),
                            controller: _descCtrl,
                            autofocus: false,
                            textCapitalization: TextCapitalization.sentences,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: _mode == HabitMode.quit
                                  ? 'Shown during 60s Urge Rescue (optional)'
                                  : 'Short cue or motivation (optional)',
                            ),
                          ),

                          const SizedBox(height: 18),

                          // Icon & Emoji Picker
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              const _SectionLabel('Icon or Emoji'),
                              Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  color: p.card,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: p.border),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _InlineSwitchPill(
                                      label: 'Icons',
                                      selected: !_showEmojiTab,
                                      accent: accent,
                                      onTap: () {
                                        _unfocusInputs();
                                        setState(() => _showEmojiTab = false);
                                      },
                                    ),
                                    _InlineSwitchPill(
                                      label: 'Emojis',
                                      selected: _showEmojiTab,
                                      accent: accent,
                                      onTap: () {
                                        _unfocusInputs();
                                        setState(() => _showEmojiTab = true);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _showEmojiTab
                                ? HabitCatalog.emojis.length
                                : HabitCatalog.icons.length,
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 52,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                            ),
                            itemBuilder: (context, idx) {
                              if (_showEmojiTab) {
                                final emoji = HabitCatalog.emojis[idx];
                                final key = 'emoji:$emoji';
                                final selected = _iconKey == key;
                                return GestureDetector(
                                  onTap: () {
                                    _unfocusInputs();
                                    HapticFeedback.selectionClick();
                                    setState(() => _iconKey = key);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 140),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? accent.withValues(alpha: 0.2)
                                          : p.card,
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: selected ? accent : p.border,
                                      ),
                                    ),
                                    child: Text(
                                      emoji,
                                      style: const TextStyle(fontSize: 18),
                                    ),
                                  ),
                                );
                              }
                              final item = HabitCatalog.icons[idx];
                              final selected = _iconKey == item.key;
                              return Semantics(
                                button: true,
                                label: item.label,
                                selected: selected,
                                child: GestureDetector(
                                  onTap: () {
                                    _unfocusInputs();
                                    HapticFeedback.selectionClick();
                                    setState(() => _iconKey = item.key);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 140),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? accent.withValues(alpha: 0.2)
                                          : p.card,
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: selected ? accent : p.border,
                                      ),
                                    ),
                                    child: Icon(
                                      item.icon,
                                      size: 19,
                                      color: selected ? accent : p.textSecondary,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),

                          const SizedBox(height: 18),

                          // Schedule (responsive Wrap so 1.55x–2.0x font scale never clips)
                          const _SectionLabel('Schedule'),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _ScheduleChip(
                                label: 'Every Day',
                                selected: _frequencyType == FrequencyType.daily,
                                accent: accent,
                                onTap: () {
                                  _unfocusInputs();
                                  setState(
                                    () => _frequencyType = FrequencyType.daily,
                                  );
                                },
                              ),
                              _ScheduleChip(
                                label: 'Weekly Goal',
                                selected:
                                    _frequencyType == FrequencyType.weekly,
                                accent: accent,
                                onTap: () {
                                  _unfocusInputs();
                                  setState(
                                    () => _frequencyType = FrequencyType.weekly,
                                  );
                                },
                              ),
                              _ScheduleChip(
                                label: 'Specific Days',
                                selected: _frequencyType ==
                                    FrequencyType.specificDays,
                                accent: accent,
                                onTap: () {
                                  _unfocusInputs();
                                  setState(
                                    () => _frequencyType =
                                        FrequencyType.specificDays,
                                  );
                                },
                              ),
                            ],
                          ),
                          if (_frequencyType == FrequencyType.weekly) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Text(
                                  '$_frequencyTarget days / week',
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Expanded(
                                  child: Slider(
                                    value: _frequencyTarget.toDouble(),
                                    min: 1,
                                    max: 7,
                                    divisions: 6,
                                    activeColor: accent,
                                    onChanged: (v) => setState(
                                      () => _frequencyTarget = v.round(),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (_frequencyType == FrequencyType.specificDays) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: List.generate(7, (i) {
                                final dayNum = i + 1;
                                const names = [
                                  'M',
                                  'T',
                                  'W',
                                  'T',
                                  'F',
                                  'S',
                                  'S',
                                ];
                                final on = _frequencyDays.contains(dayNum);
                                return GestureDetector(
                                  onTap: () {
                                    _unfocusInputs();
                                    setState(() {
                                      if (on && _frequencyDays.length > 1) {
                                        _frequencyDays.remove(dayNum);
                                      } else {
                                        _frequencyDays.add(dayNum);
                                      }
                                    });
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 150),
                                    width: 44,
                                    height: 44,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: on ? accent : p.card,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: on ? accent : p.border,
                                      ),
                                    ),
                                    child: Text(
                                      names[i],
                                      style: TextStyle(
                                        color:
                                            on ? Colors.white : p.textSecondary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ],

                          // Optional Android Health Connect Auto-Tracking for numeric goals
                          if (_mode == HabitMode.build &&
                              _trackingType != TrackingType.boolean) ...[
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                const Expanded(
                                  child: _SectionLabel(
                                    'Health Connect Auto-Track (Optional)',
                                  ),
                                ),
                                if (isAndroid && _healthMetric != null)
                                  TextButton(
                                    onPressed: () {
                                      HealthConnectService.instance
                                          .openHealthConnectSettings();
                                    },
                                    child: Text(
                                      'Permissions',
                                      style: TextStyle(
                                        color: accent,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _ScheduleChip(
                                  label: 'Manual Only',
                                  selected: _healthMetric == null,
                                  accent: accent,
                                  onTap: () =>
                                      setState(() => _healthMetric = null),
                                ),
                                ...HealthMetricCatalog.metrics.map((m) {
                                  final selected = _healthMetric == m.id;
                                  return _ScheduleChip(
                                    label: m.label,
                                    selected: selected,
                                    accent: accent,
                                    onTap: () {
                                      _unfocusInputs();
                                      setState(() {
                                        _healthMetric = m.id;
                                        _unitCtrl.text = m.defaultUnit;
                                        _targetCtrl.text = m.defaultTarget ==
                                                m.defaultTarget.roundToDouble()
                                            ? m.defaultTarget.toInt().toString()
                                            : m.defaultTarget.toString();
                                        _targetError = null;
                                      });
                                    },
                                  );
                                }),
                              ],
                            ),
                          ],

                          const SizedBox(height: 18),

                          // Category (>= 44-48dp accessible pills)
                          const _SectionLabel('Category'),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children:
                                HabitCatalog.editableCategories.map((cat) {
                              final selected = _category == cat;
                              return GestureDetector(
                                onTap: () {
                                  _unfocusInputs();
                                  setState(() => _category = cat);
                                },
                                child: Container(
                                  constraints:
                                      const BoxConstraints(minHeight: 44),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? accent.withValues(alpha: 0.18)
                                        : p.card,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: selected ? accent : p.border,
                                    ),
                                  ),
                                  child: Text(
                                    cat,
                                    style: TextStyle(
                                      color:
                                          selected ? accent : p.textSecondary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                  ],
                ),
              ),

              // Sticky thumb-zone full-width primary CTA
              Padding(
                padding: EdgeInsets.fromLTRB(
                  22,
                  8,
                  22,
                  MediaQuery.of(context).padding.bottom + 14,
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _save,
                    child: Text(
                      _isEdit ? 'Save' : 'Create',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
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

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        color: palette.textMuted,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.0,
      ),
    );
  }
}

class _GoalStyleCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _GoalStyleCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minHeight: 50),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
          decoration: BoxDecoration(
            color: selected ? accent.withValues(alpha: 0.18) : palette.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? accent : palette.border,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 17,
                color: selected ? accent : palette.textSecondary,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected ? accent : palette.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScheduleChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _ScheduleChip({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.18) : palette.card,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected ? accent : palette.border,
            width: selected ? 1.4 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? accent : palette.textSecondary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _InlineSwitchPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _InlineSwitchPill({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        constraints: const BoxConstraints(minHeight: 36),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : palette.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
