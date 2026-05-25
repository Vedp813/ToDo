import 'package:flutter/material.dart';
import '../services/leaderboard_service.dart';
import '../state/app_state.dart';
import '../theme.dart';

class BoardScreen extends StatefulWidget {
  final AppState state;

  const BoardScreen({required this.state, super.key});

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  late Future<LeaderboardResponse> _leaderboardFuture;
  late PageController _pageController;
  int _pageIndex = 0;

  @override
  void initState() {
    super.initState();
    _leaderboardFuture = LeaderboardService().fetchLeaderboard();
    _pageController = PageController(initialPage: 0);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);

    return SafeArea(
      child: FutureBuilder<LeaderboardResponse>(
        future: _leaderboardFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator.adaptive());
          }

          if (snapshot.hasError) {
            return _LeaderboardErrorView(
              message: snapshot.error.toString(),
              onRetry: () {
                setState(() {
                  _leaderboardFuture = LeaderboardService().fetchLeaderboard();
                });
              },
            );
          }

          final leaderboard = snapshot.data;
          if (leaderboard == null) {
            return _LeaderboardErrorView(
              message: 'No leaderboard data returned.',
              onRetry: () {
                setState(() {
                  _leaderboardFuture = LeaderboardService().fetchLeaderboard();
                });
              },
            );
          }

          // Use a PageView + bottom pager dots instead of top TabBar
          return Column(
            children: [
              Builder(
                builder: (context) {
                  final titles = [
                    'Current Streak',
                    'Max Streak',
                    'Perfect Days',
                  ];
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                    child: Text(
                      titles[_pageIndex],
                      style: TextStyle(
                        fontSize: AppTextSize.s20,
                        fontWeight: FontWeight.w700,
                        color: Colors.black,
                        letterSpacing: -0.4,
                      ),
                    ),
                  );
                },
              ),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (i) => setState(() => _pageIndex = i),
                  children: [
                    _LeaderboardTabPage(
                      title: 'Current Streak',
                      subtitle: 'Top holders',
                      section: leaderboard.currentStreak,
                      scoreLabel: 'current_streak',
                    ),
                    _LeaderboardTabPage(
                      title: 'Max Streak',
                      subtitle: 'Top holders',
                      section: leaderboard.maxStreak,
                      scoreLabel: 'max_streak',
                    ),
                    _LeaderboardTabPage(
                      title: 'Perfect Days',
                      subtitle: 'Top holders',
                      section: leaderboard.perfectDays,
                      scoreLabel: 'perfect_days',
                    ),
                  ],
                ),
              ),
              // Show user's rank when not in the visible 1-10 range
              Builder(
                builder: (context) {
                  final currentSection = _pageIndex == 0
                      ? leaderboard.currentStreak
                      : _pageIndex == 1
                      ? leaderboard.maxStreak
                      : leaderboard.perfectDays;
                  final myRank = currentSection.myRank;
                  // Show bottom rank only when myRank exists and is > 10
                  if (myRank > 10) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: colors.accent.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: colors.accent.withOpacity(0.22),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Your rank',
                              style: TextStyle(
                                fontSize: AppTextSize.s12,
                                color: colors.inactive,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '#$myRank',
                              style: TextStyle(
                                fontSize: AppTextSize.s15,
                                fontWeight: FontWeight.w700,
                                color: colors.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
              // Bottom pager (three dots - smaller)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 6, 0, 12),
                child: SizedBox(
                  height: 24,
                  child: Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(3, (i) {
                        final selected = i == _pageIndex;
                        return GestureDetector(
                          onTap: () => _pageController.animateToPage(
                            i,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut,
                          ),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            width: selected ? 8 : 5,
                            height: selected ? 8 : 5,
                            decoration: BoxDecoration(
                              color: selected
                                  ? colors.accent
                                  : colors.inactive.withOpacity(0.3),
                              shape: BoxShape.circle,
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LeaderboardTabPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final LeaderboardSection section;
  final String scoreLabel;

  const _LeaderboardTabPage({
    required this.title,
    required this.subtitle,
    required this.section,
    required this.scoreLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final podium = section.top10.take(3).toList();
    final others = section.top10.skip(3).take(7).toList(); // show ranks 4..10
    final myRank = section.myRank;

    return Column(
      children: [
        if (podium.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (podium.length > 1) ...[
                  Expanded(
                    flex: 1,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: _PodiumChip(
                        rank: 2,
                        entry: podium[1],
                        scoreLabel: scoreLabel,
                        height: 90,
                        highlighted: myRank == 2,
                      ),
                    ),
                  ),
                ],
                Expanded(
                  flex: 1,
                  child: _PodiumChip(
                    rank: 1,
                    entry: podium[0],
                    scoreLabel: scoreLabel,
                    height: 110,
                    highlighted: myRank == 1,
                  ),
                ),
                if (podium.length > 2) ...[
                  Expanded(
                    flex: 1,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8.0),
                      child: _PodiumChip(
                        rank: 3,
                        entry: podium[2],
                        scoreLabel: scoreLabel,
                        height: 84,
                        highlighted: myRank == 3,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ] else
          const SizedBox(height: 16),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            children: [
              ...others.asMap().entries.map(
                (entry) => _LeaderboardRow(
                  rank: entry.key + 4,
                  entry: entry.value,
                  scoreLabel: scoreLabel,
                  highlighted: (entry.key + 4) == myRank,
                ),
              ),
              if (others.isEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.border),
                  ),
                  child: Text(
                    'No additional users yet.',
                    style: TextStyle(
                      fontSize: AppTextSize.s12,
                      color: colors.inactive,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _PodiumChip extends StatelessWidget {
  final int rank;
  final LeaderboardEntry entry;
  final String scoreLabel;
  final double height;
  final bool highlighted;

  const _PodiumChip({
    required this.rank,
    required this.entry,
    required this.scoreLabel,
    required this.height,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final medals = {1: '🥇', 2: '🥈', 3: '🥉'};

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: highlighted ? colors.accent.withOpacity(0.12) : colors.inputFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highlighted ? colors.accent.withOpacity(0.28) : colors.border,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(medals[rank] ?? '', style: TextStyle(fontSize: AppTextSize.s18)),
          const SizedBox(height: 4),
          Text(
            '${entry.score}',
            style: TextStyle(
              fontSize: AppTextSize.s20,
              fontWeight: FontWeight.w700,
              color: highlighted ? colors.accent : colors.text,
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6.0),
            child: Text(
              entry.name,
              style: TextStyle(
                fontSize: AppTextSize.s12,
                color: colors.inactive,
              ),
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _LeaderboardRow extends StatelessWidget {
  final int rank;
  final LeaderboardEntry entry;
  final String scoreLabel;
  final bool highlighted;

  const _LeaderboardRow({
    required this.rank,
    required this.entry,
    required this.scoreLabel,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);
    final rankColors = {
      1: const Color(0xFFEF9F27),
      2: const Color(0xFFB4B2A9),
      3: const Color(0xFFBA7517),
    };
    final rankColor = rankColors[rank] ?? colors.inactive;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: highlighted ? colors.accent.withOpacity(0.08) : colors.inputFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: highlighted ? colors.accent.withOpacity(0.22) : colors.border,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            child: Text(
              '$rank',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppTextSize.s13,
                color: highlighted ? colors.accent : rankColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Text(
              _initials(entry.name),
              style: TextStyle(
                fontSize: AppTextSize.s11,
                fontWeight: FontWeight.w500,
                color: colors.text,
              ),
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
                    fontSize: AppTextSize.s13,
                    color: highlighted ? colors.accent : colors.text,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${entry.score}',
                style: TextStyle(
                  fontSize: AppTextSize.s14,
                  fontWeight: FontWeight.w500,
                  color: highlighted ? colors.accent : colors.accent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final word = parts.first;
      if (word.length == 1) return word.toUpperCase();
      return word.substring(0, 2).toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }
}

class _LeaderboardErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _LeaderboardErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Could not load leaderboard',
              style: TextStyle(
                fontSize: AppTextSize.s16,
                fontWeight: FontWeight.w700,
                color: colors.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: AppTextSize.s12, color: colors.muted),
            ),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
