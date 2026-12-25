import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/habit.dart';
import '../state/habit_store.dart';
import '../theme/app_theme.dart';
import '../theme/habit_catalog.dart';
import '../widgets/habit_icon.dart';

/// Streamlined, friendly Habit Editor using progressive disclosure:
/// Create any habit in 3 seconds (Name + Color + Goal Type + Optional Reminder),
/// with 1-tap expandable "More Options" for Icons/Emojis, Schedule, Category & Notes.
Future<void> showHabitEditorSheet(BuildContext context, {Habit? existing}) {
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
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _targetCtrl.dispose();
    _unitCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickReminderTime() async {
    TimeOfDay initial = const TimeOfDay(hour: 9, minute: 0);
    if (_reminderTime != null && _reminderTime!.contains(':')) {
      final parts = _reminderTime!.split(':');
      final h = int.tryParse(parts[0]) ?? 9;
      final m = int.tryParse(parts[1]) ?? 0;
      initial = TimeOfDay(hour: h, minute: m);
    }
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      setState(() {
        _reminderTime =
            '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Give your habit a name first')),
      );
      return;
    }

    final store = HabitStoreScope.of(context);
    final isQuit = _mode == HabitMode.quit;
    final tracking = isQuit ? TrackingType.boolean : _trackingType;
    double target = 1.0;
    if (!isQuit && tracking != TrackingType.boolean) {
      target = double.tryParse(_targetCtrl.text.trim()) ?? 1.0;
      if (target <= 0) target = 1.0;
    }

    final sortedDays = _frequencyDays.toList()..sort();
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
      );
    }

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = HabitPalette.of(context);
    final accent = HabitCatalog.parseColor(_colorHex);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return DraggableScrollableSheet(
      initialChildSize: 0.86,
      minChildSize: 0.55,
      maxChildSize: 0.95,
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
                        Text(
                          _isEdit ? 'Edit Habit' : 'New Habit',
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Close',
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
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
                  children: [
                    // 1. Live Preview Card (tapping the icon opens Icon/Emoji picker!)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: p.card,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: accent.withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _showMoreOptions = true);
                            },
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
                          const SizedBox(width: 12),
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
                                          ? 'Quit mode · Clean streak'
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

                    // 2. Habit Name
                    const _SectionLabel('Habit Name'),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _nameCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: _mode == HabitMode.quit
                            ? 'e.g. No Late Scrolling, No Sugar'
                            : 'e.g. Morning Walk, Read 15 mins',
                      ),
                    ),

                    const SizedBox(height: 18),

                    // 3. Clean Horizontal Color Strip
                    const _SectionLabel('Color'),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 38,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: HabitCatalog.colors.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (context, idx) {
                          final c = HabitCatalog.colors[idx];
                          final selected =
                              _colorHex.toUpperCase() == c.hex.toUpperCase();
                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _colorHex = c.hex);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              width: 38,
                              height: 38,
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
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 18),

                    // 4. Unified Simple Goal Type (1 row instead of separate Mode + Tracking!)
                    const _SectionLabel('Goal Style'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _MiniChip(
                          label: 'Yes / No',
                          selected: _mode == HabitMode.build &&
                              _trackingType == TrackingType.boolean,
                          accent: accent,
                          onTap: () => setState(() {
                            _mode = HabitMode.build;
                            _trackingType = TrackingType.boolean;
                            _targetCtrl.text = '1';
                          }),
                        ),
                        const SizedBox(width: 7),
                        _MiniChip(
                          label: 'Count',
                          selected: _mode == HabitMode.build &&
                              _trackingType == TrackingType.count,
                          accent: accent,
                          onTap: () => setState(() {
                            _mode = HabitMode.build;
                            _trackingType = TrackingType.count;
                            if (_targetCtrl.text == '1') _targetCtrl.text = '8';
                            if (_unitCtrl.text.isEmpty) {
                              _unitCtrl.text = 'times';
                            }
                          }),
                        ),
                        const SizedBox(width: 7),
                        _MiniChip(
                          label: 'Measurement',
                          selected: _mode == HabitMode.build &&
                              _trackingType == TrackingType.measurement,
                          accent: accent,
                          onTap: () => setState(() {
                            _mode = HabitMode.build;
                            _trackingType = TrackingType.measurement;
                            if (_targetCtrl.text == '1') _targetCtrl.text = '5';
                            if (_unitCtrl.text.isEmpty) _unitCtrl.text = 'km';
                          }),
                        ),
                        const SizedBox(width: 7),
                        _MiniChip(
                          label: 'Quit Bad Habit',
                          selected: _mode == HabitMode.quit,
                          accent: accent,
                          onTap: () => setState(() {
                            _mode = HabitMode.quit;
                            _trackingType = TrackingType.boolean;
                            if (_category == 'General') _category = 'Quit';
                          }),
                        ),
                      ],
                    ),
                    if (_mode == HabitMode.build &&
                        _trackingType != TrackingType.boolean) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _targetCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Daily Target',
                                hintText: '8',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _unitCtrl,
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

                    // 5. Smart Local Reminder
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
                                  'Smart on-device nudge · skips once done',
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
                              onPressed: () =>
                                  setState(() => _reminderTime = null),
                              icon: Icon(
                                Icons.close_rounded,
                                color: p.textMuted,
                                size: 18,
                              ),
                              tooltip: 'Clear reminder',
                            ),
                          TextButton(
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

                    // 6. Progressive Disclosure: Expandable "Icon, Schedule & Details"
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _showMoreOptions = !_showMoreOptions);
                      },
                      child: Container(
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

                    if (_showMoreOptions) ...[
                      const SizedBox(height: 16),

                      // Optional Motivation / Description
                      const _SectionLabel('Motivation Note'),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _descCtrl,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Short cue or motivation (optional)',
                        ),
                      ),

                      const SizedBox(height: 18),

                      // Icon & Emoji Picker
                      Row(
                        children: [
                          const _SectionLabel('Icon or Emoji'),
                          const Spacer(),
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
                                  onTap: () =>
                                      setState(() => _showEmojiTab = false),
                                ),
                                _InlineSwitchPill(
                                  label: 'Emojis',
                                  selected: _showEmojiTab,
                                  accent: accent,
                                  onTap: () =>
                                      setState(() => _showEmojiTab = true),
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
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 8,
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
                          return GestureDetector(
                            onTap: () {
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
                          );
                        },
                      ),

                      const SizedBox(height: 18),

                      // Schedule
                      const _SectionLabel('Schedule'),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _MiniChip(
                            label: 'Every Day',
                            selected: _frequencyType == FrequencyType.daily,
                            accent: accent,
                            onTap: () => setState(
                              () => _frequencyType = FrequencyType.daily,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _MiniChip(
                            label: 'Weekly Goal',
                            selected: _frequencyType == FrequencyType.weekly,
                            accent: accent,
                            onTap: () => setState(
                              () => _frequencyType = FrequencyType.weekly,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _MiniChip(
                            label: 'Specific Days',
                            selected:
                                _frequencyType == FrequencyType.specificDays,
                            accent: accent,
                            onTap: () => setState(
                              () => _frequencyType = FrequencyType.specificDays,
                            ),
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
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: List.generate(7, (i) {
                            final dayNum = i + 1;
                            const names = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                            final on = _frequencyDays.contains(dayNum);
                            return GestureDetector(
                              onTap: () {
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
                                width: 38,
                                height: 38,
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

                      const SizedBox(height: 18),

                      // Category
                      const _SectionLabel('Category'),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: HabitCatalog.editableCategories.map((cat) {
                          final selected = _category == cat;
                          return GestureDetector(
                            onTap: () => setState(() => _category = cat),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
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
                                  color: selected ? accent : p.textSecondary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),

              // Sticky thumb-zone full-width primary CTA (Gita standard)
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

class _MiniChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _MiniChip({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color:
                selected ? accent.withValues(alpha: 0.18) : palette.card,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? accent : palette.border,
              width: selected ? 1.4 : 1.0,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? accent : palette.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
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
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
