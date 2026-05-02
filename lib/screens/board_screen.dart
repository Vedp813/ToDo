import 'package:flutter/material.dart';
import '../state/app_state.dart';
import '../theme.dart';

class BoardScreen extends StatelessWidget {
  final AppState state;
  const BoardScreen({required this.state, super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final entries = [
      _BoardEntry(rank: 1, initials: 'AK', name: 'alex k.', streak: 34, pts: 486, avatarColor: const Color(0xFF2A2218), textColor: const Color(0xFFEF9F27)),
      _BoardEntry(rank: 2, initials: 'PM', name: 'priya m.', streak: 28, pts: 401, avatarColor: const Color(0xFF1A2028), textColor: const Color(0xFF85B7EB)),
      _BoardEntry(rank: 3, initials: 'JT', name: 'james t.', streak: 21, pts: 312, avatarColor: const Color(0xFF1A2218), textColor: const Color(0xFF97C459)),
      _BoardEntry(rank: 4, initials: 'SR', name: 'sarah r.', streak: 17, pts: 245, avatarColor: const Color(0xFF1A1A2E), textColor: const Color(0xFFAFA9EC)),
      _BoardEntry(rank: 5, initials: 'DL', name: 'dan l.', streak: 14, pts: 198, avatarColor: const Color(0xFF1A1A2E), textColor: colors.muted),
      _BoardEntry(rank: 6, initials: 'MR', name: 'mia r.', streak: 10, pts: 142, avatarColor: const Color(0xFF1A1A2E), textColor: colors.muted),
      _BoardEntry(rank: 7, initials: 'you', name: 'you', streak: state.currentStreak, pts: 98, avatarColor: const Color(0xFF2A1A3E), textColor: colors.accent, isMe: true),
    ];

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        children: [
          Text(
            'discipline board',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: colors.text,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'global streak leaders',
            style: TextStyle(fontSize: 13, color: colors.inactive),
          ),
          const SizedBox(height: 24),

          // Podium
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _PodiumChip(rank: 2, entry: entries[1], height: 80),
              const SizedBox(width: 8),
              _PodiumChip(rank: 1, entry: entries[0], height: 100),
              const SizedBox(width: 8),
              _PodiumChip(rank: 3, entry: entries[2], height: 64),
            ],
          ),
          const SizedBox(height: 20),

          // Full list
          ...entries.map((e) => _BoardRow(entry: e)),
          const SizedBox(height: 20),

          // Points explainer
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'HOW POINTS WORK',
                  style: TextStyle(fontSize: 10, color: colors.muted, letterSpacing: 1.0),
                ),
                const SizedBox(height: 8),
                Text(
                  '+1 pt per task  ·  +5 streak bonus/day  ·  +50 on 30-day milestone',
                  style: TextStyle(fontSize: 12, color: colors.muted, height: 1.6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BoardEntry {
  final int rank;
  final String initials;
  final String name;
  final int streak;
  final int pts;
  final Color avatarColor;
  final Color textColor;
  final bool isMe;

  const _BoardEntry({
    required this.rank,
    required this.initials,
    required this.name,
    required this.streak,
    required this.pts,
    required this.avatarColor,
    required this.textColor,
    this.isMe = false,
  });
}

class _PodiumChip extends StatelessWidget {
  final int rank;
  final _BoardEntry entry;
  final double height;

  const _PodiumChip({required this.rank, required this.entry, required this.height});

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final medals = {1: '🥇', 2: '🥈', 3: '🥉'};
    return Expanded(
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
            children: [
            Text(medals[rank]!, style: const TextStyle(fontSize: 20)),
            const SizedBox(height: 4),
            Text(
              '${entry.streak}',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: entry.textColor),
            ),
            Text(
              entry.name,
              style: TextStyle(fontSize: 10, color: colors.inactive),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _BoardRow extends StatelessWidget {
  final _BoardEntry entry;

  const _BoardRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final rankColors = {1: const Color(0xFFEF9F27), 2: const Color(0xFFB4B2A9), 3: const Color(0xFFBA7517)};
    final rankColor = rankColors[entry.rank] ?? colors.inactive;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: entry.isMe ? colors.inputFill : colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: entry.isMe
            ? Border.all(color: colors.accent, width: 1)
            : null,
      ),
      child: Row(
                children: [
                  SizedBox(
                    width: 20,
                    child: Text(
                      '${entry.rank}',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: rankColor, fontWeight: FontWeight.w500),
                    ),
                  ),
          const SizedBox(width: 12),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: entry.avatarColor,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Text(
              entry.initials,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: entry.textColor),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      style: TextStyle(
                        fontSize: 13,
                        color: entry.isMe ? colors.accent : colors.text,
                      ),
                    ),
                    Text(
                      '🔥 ${entry.streak} day streak',
                      style: TextStyle(
                        fontSize: 10,
                        color: entry.isMe ? colors.accent : colors.muted,
                      ),
                    ),
                  ],
                ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${entry.pts}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: colors.accent,
                ),
              ),
              Text(
                'pts',
                style: TextStyle(fontSize: 9, color: colors.inactive, letterSpacing: 0.4),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
