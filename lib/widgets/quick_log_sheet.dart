import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/habit.dart';
import '../state/habit_store.dart';
import '../theme/app_theme.dart';
import 'habit_icon.dart';

/// Sleek modal sheet to log exact counts, measurements, quit slips, and daily notes
/// for any calendar date.
Future<void> showQuickLogSheet({
  required BuildContext context,
  required Habit habit,
  required DateTime date,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 540),
    builder: (_) => _QuickLogSheet(habit: habit, date: dateOnly(date)),
  );
}

class _QuickLogSheet extends StatefulWidget {
  final Habit habit;
  final DateTime date;

  const _QuickLogSheet({required this.habit, required this.date});

  @override
  State<_QuickLogSheet> createState() => _QuickLogSheetState();
}

class _QuickLogSheetState extends State<_QuickLogSheet> {
  late double _value;
  late final TextEditingController _valueCtrl;
  late final TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    final entry = widget.habit.entryForDate(widget.date);
    _value = entry?.value ?? 0.0;
    _valueCtrl = TextEditingController(text: widget.habit.formattedValue(_value));
    _noteCtrl = TextEditingController(text: entry?.note ?? '');
  }

  @override
  void dispose() {
    _valueCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _setValue(double v) {
    final clamped = v < 0 ? 0.0 : double.parse(v.toStringAsFixed(2));
    setState(() {
      _value = clamped;
      _valueCtrl.text = widget.habit.formattedValue(clamped);
    });
  }

  Future<void> _save() async {
    final store = HabitStoreScope.of(context);
    HapticFeedback.mediumImpact();
    await store.setEntry(
      habitId: widget.habit.id,
      date: widget.date,
      value: _value,
      note: _noteCtrl.text,
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    final accent = widget.habit.color;
    final dateLabel = DateFormat('EEE, MMM d, yyyy').format(widget.date);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: BoxDecoration(
        color: palette.bgMiddle,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: palette.border),
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Center(
                    child: HabitIconGlyph.forHabit(widget.habit, size: 22),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.habit.name,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        dateLabel,
                        style: TextStyle(color: palette.textMuted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            if (widget.habit.isQuit)
              _buildQuitToggle(palette, accent)
            else if (widget.habit.trackingType == TrackingType.boolean)
              _buildBooleanToggle(palette, accent)
            else
              _buildNumericInput(palette, accent),

            const SizedBox(height: 18),
            Text(
              'Daily Note (optional)',
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _noteCtrl,
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'How did it go? Add context, wins, or triggers...',
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _save,
                child: const Text(
                  'Save Entry',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuitToggle(HabitPalette palette, Color accent) {
    final isClean = _value < 1.0;
    return Row(
      children: [
        Expanded(
          child: _ChoiceTile(
            selected: isClean,
            color: accent,
            icon: Icons.shield_rounded,
            title: 'Clean Day',
            subtitle: 'Stayed on track',
            onTap: () => _setValue(0.0),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _ChoiceTile(
            selected: !isClean,
            color: palette.danger,
            icon: Icons.warning_amber_rounded,
            title: 'Logged Slip',
            subtitle: 'Reset clean streak',
            onTap: () => _setValue(1.0),
          ),
        ),
      ],
    );
  }

  Widget _buildBooleanToggle(HabitPalette palette, Color accent) {
    final isDone = _value >= widget.habit.targetValue;
    return Row(
      children: [
        Expanded(
          child: _ChoiceTile(
            selected: isDone,
            color: accent,
            icon: Icons.check_circle_rounded,
            title: 'Completed',
            subtitle: 'Filled tile',
            onTap: () => _setValue(widget.habit.targetValue),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _ChoiceTile(
            selected: !isDone,
            color: palette.textMuted,
            icon: Icons.radio_button_unchecked_rounded,
            title: 'Not Done',
            subtitle: 'Empty tile',
            onTap: () => _setValue(0.0),
          ),
        ),
      ],
    );
  }

  Widget _buildNumericInput(HabitPalette palette, Color accent) {
    final target = widget.habit.targetValue;
    final unit = widget.habit.unit;
    final step = widget.habit.trackingType == TrackingType.count
        ? 1.0
        : (target >= 10 ? 1.0 : 0.5);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _RoundStepButton(
              icon: Icons.remove_rounded,
              onTap: () => _setValue(_value - step),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _valueCtrl,
                textAlign: TextAlign.center,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
                decoration: InputDecoration(
                  suffixText: unit.isNotEmpty ? unit : null,
                  suffixStyle: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onChanged: (txt) {
                  final parsed = double.tryParse(txt);
                  if (parsed != null && parsed >= 0) {
                    setState(() => _value = parsed);
                  }
                },
              ),
            ),
            const SizedBox(width: 12),
            _RoundStepButton(
              icon: Icons.add_rounded,
              color: accent,
              onTap: () => _setValue(_value + step),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _QuickChip(label: 'Clear', onTap: () => _setValue(0)),
            _QuickChip(label: '+$step', onTap: () => _setValue(_value + step)),
            _QuickChip(
              label: '50% (${widget.habit.formattedValue(target * 0.5)})',
              onTap: () => _setValue(target * 0.5),
            ),
            _QuickChip(
              label: 'Goal (${widget.habit.formattedValue(target)})',
              highlightColor: accent,
              onTap: () => _setValue(target),
            ),
          ],
        ),
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  final bool selected;
  final Color color;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ChoiceTile({
    required this.selected,
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.16) : palette.cardElevated,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? color : palette.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: selected ? color : palette.textMuted, size: 26),
            const SizedBox(height: 6),
            Text(
              title,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              subtitle,
              style: TextStyle(color: palette.textMuted, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundStepButton extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final VoidCallback onTap;

  const _RoundStepButton({required this.icon, this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    final bg = color ?? palette.cardElevated;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: color == null ? Border.all(color: palette.border) : null,
        ),
        child: Icon(
          icon,
          color: color != null ? Colors.white : palette.textPrimary,
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  final String label;
  final Color? highlightColor;
  final VoidCallback onTap;

  const _QuickChip({
    required this.label,
    this.highlightColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = HabitPalette.of(context);
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: highlightColor != null
              ? highlightColor!.withValues(alpha: 0.16)
              : palette.cardElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: highlightColor?.withValues(alpha: 0.5) ?? palette.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: highlightColor ?? palette.textSecondary,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
