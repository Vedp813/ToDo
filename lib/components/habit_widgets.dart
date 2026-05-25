import 'package:flutter/material.dart';

import '../theme.dart';

class HabitTaskRow extends StatelessWidget {
  final String title;
  final bool isDone;
  final bool editable;
  final bool showLeadingToggle;
  final VoidCallback? onToggle;
  final VoidCallback? onEditTap;
  final bool isEditing;
  final TextEditingController? editController;
  final ValueChanged<String>? onEditSubmitted;
  final bool showDivider;

  const HabitTaskRow({
    super.key,
    required this.title,
    this.isDone = false,
    this.editable = false,
    this.showLeadingToggle = true,
    this.onToggle,
    this.onEditTap,
    this.isEditing = false,
    this.editController,
    this.onEditSubmitted,
    this.showDivider = true,
  }) : assert(
          !isEditing || editController != null,
          'editController is required when isEditing is true',
        );

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);

    return Container(
      color: colors.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                if (showLeadingToggle) ...[
                  GestureDetector(
                    onTap: editable ? onToggle : null,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: isDone ? colors.accent : Colors.transparent,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDone ? colors.accent : colors.inactive,
                          width: 1.4,
                        ),
                      ),
                      child: isDone
                          ? const Icon(Icons.check, size: 14, color: Colors.white)
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: GestureDetector(
                    onTap: editable && onEditTap != null ? onEditTap : null,
                    child: SizedBox(
                      height: 24,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: isEditing
                            ? TextField(
                                controller: editController,
                                autofocus: true,
                                textInputAction: TextInputAction.done,
                                onSubmitted: onEditSubmitted,
                                onTapOutside: (_) =>
                                    onEditSubmitted?.call(editController!.text),
                                minLines: 1,
                                maxLines: 1,
                                textAlignVertical: TextAlignVertical.center,
                                decoration: const InputDecoration(
                                  isDense: true,
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.zero,
                                ),
                                style: TextStyle(
                                  fontSize: AppTextSize.s15,
                                  color: colors.text,
                                ),
                              )
                            : Text(
                                title,
                                style: TextStyle(
                                  fontSize: AppTextSize.s15,
                                  fontWeight: FontWeight.w400,
                                  color: isDone ? colors.low : colors.text,
                                  decoration:
                                      isDone ? TextDecoration.lineThrough : null,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
                if (isEditing)
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Center(
                      child: Icon(Icons.edit, size: 14, color: colors.muted),
                    ),
                  ),
              ],
            ),
          ),
          if (showDivider) Divider(color: colors.divider, height: 1),
        ],
      ),
    );
  }
}

class AddHabitButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;
  final String label;

  const AddHabitButton({
    super.key,
    required this.enabled,
    required this.onTap,
    this.label = 'Add Habit',
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);

    return InkWell(
      onTap: enabled ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: enabled ? colors.accent : colors.cardBorder,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.add,
                size: 16,
                color: enabled ? Colors.white : colors.inactive,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: AppTextSize.s15,
                  fontWeight: FontWeight.w500,
                  color: enabled ? colors.low : colors.inactive,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
