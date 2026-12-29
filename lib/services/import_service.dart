import 'dart:convert';
import '../models/habit.dart';
import '../theme/habit_catalog.dart';

/// Auto-detecting Competitor & Backup Importer supporting:
/// 1. To-Done JSON (`{"app": "To-Done", "habits": [...]}`)
/// 2. HabitKit JSON (`{"habits": [...]}` or `[...]` with `completions` / `dates` / `emoji` / `color`)
/// 3. Loop Habit Tracker CSV (both wide `Checkmarks.csv` `Date,HabitA,HabitB` and long `Habit,Date,Value,Notes`)
class UniversalImportService {
  static List<Habit> parseAnyFormat(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Backup input is empty.');
    }

    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      return _parseJsonFormats(trimmed);
    }

    return _parseCsvFormats(trimmed);
  }

  static List<Habit> _parseJsonFormats(String rawJson) {
    final decoded = jsonDecode(rawJson);
    List<dynamic>? rawList;

    if (decoded is List) {
      rawList = decoded;
    } else if (decoded is Map<String, dynamic>) {
      if (decoded['habits'] is List) {
        rawList = decoded['habits'] as List;
      } else if (decoded['data'] is List) {
        rawList = decoded['data'] as List;
      }
    }

    if (rawList == null) {
      throw const FormatException('Unrecognized JSON backup structure.');
    }

    final now = DateTime.now().toUtc();
    final results = <Habit>[];

    for (var idx = 0; idx < rawList.length; idx++) {
      final item = rawList[idx];
      if (item is! Map<String, dynamic>) continue;

      // Check if this is a HabitKit-style habit object (has `completions` or `dates` or `emoji` without `tracking_type`)
      final isHabitKitShape = item.containsKey('completions') ||
          item.containsKey('completedDates') ||
          item.containsKey('dates') ||
          (item.containsKey('emoji') && !item.containsKey('tracking_type'));

      if (!isHabitKitShape && item.containsKey('name')) {
        final parsed = Habit.fromJson(item);
        results.add(parsed);
        continue;
      }

      // Parse HabitKit export format
      final name = (item['name'] ?? item['title'] ?? 'Imported Habit').toString().trim();
      final desc = (item['description'] ?? item['subtitle'] ?? '').toString().trim();
      final rawEmoji = (item['emoji'] ?? '').toString().trim();
      final icon = rawEmoji.isNotEmpty
          ? 'emoji:$rawEmoji'
          : (item['icon']?.toString() ?? 'bolt');
      final rawColor = (item['color'] ?? item['colorHex'] ?? '').toString().trim();
      final colorHex = rawColor.startsWith('#') && rawColor.length == 7
          ? rawColor
          : HabitCatalog.colors[idx % HabitCatalog.colors.length].hex;
      final id = (item['id'] ?? item['uuid'] ?? 'hk_${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}_$idx')
          .toString();

      final entries = <String, HabitEntry>{};
      final rawCompletions =
          item['completions'] ?? item['completedDates'] ?? item['dates'] ?? item['entries'];

      if (rawCompletions is List) {
        for (final comp in rawCompletions) {
          if (comp is String && comp.length >= 10) {
            final dateKey = comp.substring(0, 10);
            if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dateKey)) {
              entries[dateKey] = HabitEntry(
                id: '${id}_$dateKey',
                habitId: id,
                date: dateKey,
                value: 1.0,
                updatedAt: now,
              );
            }
          } else if (comp is Map<String, dynamic>) {
            final rawDate = (comp['date'] ?? comp['day'] ?? '').toString();
            if (rawDate.length >= 10) {
              final dateKey = rawDate.substring(0, 10);
              if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dateKey)) {
                final val = (comp['value'] ?? comp['count'] ?? 1) as num;
                entries[dateKey] = HabitEntry(
                  id: '${id}_$dateKey',
                  habitId: id,
                  date: dateKey,
                  value: val.toDouble() <= 0 ? 1.0 : val.toDouble(),
                  note: comp['note']?.toString(),
                  updatedAt: now,
                );
              }
            }
          }
        }
      }

      DateTime earliest = now;
      for (final dKey in entries.keys) {
        try {
          final dt = parseDateKey(dKey).toUtc();
          if (dt.isBefore(earliest)) earliest = dt;
        } catch (_) {}
      }

      results.add(
        Habit(
          id: id,
          name: name.isEmpty ? 'Habit ${idx + 1}' : name,
          description: desc,
          icon: icon,
          colorHex: colorHex,
          sortOrder: idx,
          createdAt: earliest,
          updatedAt: now,
          entries: entries,
        ),
      );
    }

    return results;
  }

  static List<Habit> _parseCsvFormats(String rawCsv) {
    final lines = const LineSplitter()
        .convert(rawCsv)
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    if (lines.length < 2) {
      throw const FormatException('CSV must include a header row and at least one data row.');
    }

    final header = _splitCsvRow(lines.first);
    if (header.length < 2) {
      throw const FormatException('Invalid CSV columns.');
    }

    final lowerHeader = header.map((h) => h.toLowerCase().trim()).toList();
    final now = DateTime.now().toUtc();

    // Format A: Long CSV (`Habit,Date,Value,Notes` or `Name,Date,Value`)
    final habitCol = lowerHeader.indexWhere((h) => h == 'habit' || h == 'name' || h == 'title');
    final dateCol = lowerHeader.indexWhere((h) => h == 'date' || h == 'timestamp' || h == 'day');
    if (habitCol != -1 && dateCol != -1) {
      final valCol = lowerHeader.indexWhere((h) => h == 'value' || h == 'count' || h == 'status');
      final noteCol = lowerHeader.indexWhere((h) => h == 'note' || h == 'notes');

      final byName = <String, Map<String, HabitEntry>>{};
      for (var r = 1; r < lines.length; r++) {
        final cols = _splitCsvRow(lines[r]);
        if (cols.length <= habitCol || cols.length <= dateCol) continue;
        final hName = cols[habitCol].trim();
        final rawDate = cols[dateCol].trim();
        if (hName.isEmpty || rawDate.length < 10) continue;
        final dateKey = rawDate.substring(0, 10);
        if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dateKey)) continue;

        final rawVal = valCol != -1 && cols.length > valCol ? cols[valCol].trim() : '1';
        final val = _normalizeLoopCsvValue(rawVal);
        if (val <= 0) continue;

        final note = noteCol != -1 && cols.length > noteCol && cols[noteCol].trim().isNotEmpty
            ? cols[noteCol].trim()
            : null;
        final hid = 'csv_${hName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';
        byName.putIfAbsent(hName, () => {})[dateKey] = HabitEntry(
          id: '${hid}_$dateKey',
          habitId: hid,
          date: dateKey,
          value: val,
          note: note,
          updatedAt: now,
        );
      }

      return _buildHabitsFromGroupedEntries(byName, now);
    }

    // Format B: Loop Habit Tracker `Checkmarks.csv` Wide Matrix (`Date,Habit 1,Habit 2,...`)
    if (lowerHeader.first == 'date' || lowerHeader.first == 'day' || lowerHeader.first == 'timestamp') {
      final habitNames = header.sublist(1).map((h) => h.trim()).toList();
      final byName = <String, Map<String, HabitEntry>>{
        for (final n in habitNames)
          if (n.isNotEmpty) n: <String, HabitEntry>{},
      };

      for (var r = 1; r < lines.length; r++) {
        final cols = _splitCsvRow(lines[r]);
        if (cols.length < 2) continue;
        final rawDate = cols[0].trim();
        if (rawDate.length < 10) continue;
        final dateKey = rawDate.substring(0, 10);
        if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dateKey)) continue;

        for (var c = 1; c < cols.length && (c - 1) < habitNames.length; c++) {
          final hName = habitNames[c - 1];
          if (hName.isEmpty) continue;
          final val = _normalizeLoopCsvValue(cols[c].trim());
          if (val <= 0) continue;
          final hid = 'loop_${hName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';
          byName[hName]![dateKey] = HabitEntry(
            id: '${hid}_$dateKey',
            habitId: hid,
            date: dateKey,
            value: val,
            updatedAt: now,
          );
        }
      }

      return _buildHabitsFromGroupedEntries(byName, now);
    }

    throw const FormatException('Unsupported CSV header. Expected To-Done/HabitKit JSON or Loop CSV.');
  }

  /// Loop Habit Tracker encodes boolean YES_MANUAL as `2`, YES_AUTO as `1`, SKIP as `3`,
  /// or numeric values * 1000 in some exports, while standard CSVs use `1` / `true`.
  static double _normalizeLoopCsvValue(String raw) {
    final lower = raw.toLowerCase();
    if (lower.isEmpty || lower == '0' || lower == 'false' || lower == 'no' || lower == '-1') {
      return 0.0;
    }
    if (lower == 'true' || lower == 'yes' || lower == 'done') return 1.0;
    final parsed = double.tryParse(raw);
    if (parsed == null || parsed <= 0) return 0.0;
    // Loop Checkmarks.csv uses 2 for manual checkmark
    if (parsed == 2.0) return 1.0;
    return parsed;
  }

  static List<Habit> _buildHabitsFromGroupedEntries(
    Map<String, Map<String, HabitEntry>> byName,
    DateTime now,
  ) {
    final results = <Habit>[];
    var idx = 0;
    byName.forEach((name, entries) {
      final hid = entries.values.isNotEmpty
          ? entries.values.first.habitId
          : 'csv_${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}_$idx';
      DateTime earliest = now;
      for (final dKey in entries.keys) {
        try {
          final dt = parseDateKey(dKey).toUtc();
          if (dt.isBefore(earliest)) earliest = dt;
        } catch (_) {}
      }
      results.add(
        Habit(
          id: hid,
          name: name,
          colorHex: HabitCatalog.colors[idx % HabitCatalog.colors.length].hex,
          sortOrder: idx,
          createdAt: earliest,
          updatedAt: now,
          entries: entries,
        ),
      );
      idx++;
    });
    return results;
  }

  static List<String> _splitCsvRow(String line) {
    final result = <String>[];
    final buf = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        inQuotes = !inQuotes;
      } else if ((ch == ',' || ch == ';') && !inQuotes) {
        result.add(buf.toString());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    result.add(buf.toString());
    return result;
  }
}
