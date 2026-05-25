import 'package:flutter/material.dart';

import '../theme.dart';

class UndoSnackBar extends SnackBar {
  UndoSnackBar({
    required BuildContext context,
    required String message,
    required VoidCallback onUndo,
    String actionLabel = 'Undo',
  }) : super(
          behavior: SnackBarBehavior.fixed,
          backgroundColor: AppPalette.of(context).surface,
          content: Text(
            message,
            style: TextStyle(color: AppPalette.of(context).text),
          ),
          action: SnackBarAction(
            label: actionLabel,
            textColor: AppPalette.of(context).accent,
            onPressed: onUndo,
          ),
        );
}