import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/leaderboard_service.dart';
import '../widgets/psyduck_sprite.dart';

/// Displays the real-time top 25 hackathon leaderboard from Cloud Firestore.
class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({
    super.key,
    this.currentPlayerName,
  });

  final String? currentPlayerName;

  static const Color _bgDark = Color(0xFF0F172A);
  static const Color _cardDark = Color(0xFF1E293B);
  static const Color _borderSlate = Color(0xFF334155);
  static const Color _skyBlue = Color(0xFF38BDF8);
  static const Color _gold = Color(0xFFFACC15);
  static const Color _silver = Color(0xFFCBD5E1);
  static const Color _bronze = Color(0xFFD97706);

  @override
  Widget build(BuildContext context) {
    final leaderboardService = LeaderboardService.instance;

    return Scaffold(
      backgroundColor: _bgDark,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                _buildHeader(context),
                Expanded(
                  child: leaderboardService.isFirebaseReady
                      ? _buildLiveStream(leaderboardService)
                      : _buildFirebaseNotConfiguredCard(leaderboardService),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            style: IconButton.styleFrom(
              backgroundColor: _cardDark,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: _borderSlate),
              ),
            ),
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: 'Back',
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LIVE LEADERBOARD',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.1,
                  ),
                ),
                Text(
                  'Top 25 Hackathon Flyers',
                  style: TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _cardDark,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: LeaderboardService.instance.isFirebaseReady
                    ? const Color(0xFF22C55E).withValues(alpha: 0.5)
                    : _borderSlate,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: LeaderboardService.instance.isFirebaseReady
                        ? const Color(0xFF22C55E)
                        : const Color(0xFFF59E0B),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  LeaderboardService.instance.isFirebaseReady
                      ? 'LIVE'
                      : 'LOCAL',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveStream(LeaderboardService leaderboardService) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: leaderboardService.topScoresStream(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildMessageState(
            icon: Icons.cloud_off_rounded,
            iconColor: const Color(0xFFEF4444),
            title: 'Could not load rankings',
            subtitle:
                'Check your internet connection or Firestore security rules.',
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: _skyBlue),
          );
        }

        final docs = snapshot.data?.docs ?? const [];
        if (docs.isEmpty) {
          return _buildMessageState(
            showPsyduck: true,
            title: 'No scores yet!',
            subtitle: 'Be the first attendee to set a high score on the board.',
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: docs.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final data = docs[index].data();
            final name = (data['name'] as String?)?.trim() ?? 'Anonymous';
            final rawScore = data['score'];
            final score = rawScore is int
                ? rawScore
                : (rawScore is num ? rawScore.toInt() : 0);
            final rank = index + 1;
            final isCurrentPlayer = currentPlayerName != null &&
                currentPlayerName!.trim().isNotEmpty &&
                name.toLowerCase() == currentPlayerName!.trim().toLowerCase();

            return _LeaderboardRow(
              rank: rank,
              name: name,
              score: score,
              isCurrentPlayer: isCurrentPlayer,
            );
          },
        );
      },
    );
  }

  Widget _buildFirebaseNotConfiguredCard(LeaderboardService service) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _cardDark,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderSlate),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const PsyduckSprite(size: 72, tiltEnabled: false),
              const SizedBox(height: 16),
              const Text(
                'Firebase Not Configured Yet',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Run FlutterFire CLI (`flutterfire configure`) or add your platform Firebase config files to sync live hackathon rankings.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: _bgDark,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _gold.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.emoji_events_rounded, color: _gold),
                    const SizedBox(width: 10),
                    Text(
                      'Session Best: ${service.sessionBestScore}',
                      style: const TextStyle(
                        color: _gold,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageState({
    IconData? icon,
    Color? iconColor,
    bool showPsyduck = false,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _cardDark,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _borderSlate),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showPsyduck)
                const PsyduckSprite(size: 72, tiltEnabled: false)
              else if (icon != null)
                Icon(icon, size: 48, color: iconColor ?? _skyBlue),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeaderboardRow extends StatelessWidget {
  const _LeaderboardRow({
    required this.rank,
    required this.name,
    required this.score,
    required this.isCurrentPlayer,
  });

  final int rank;
  final String name;
  final int score;
  final bool isCurrentPlayer;

  @override
  Widget build(BuildContext context) {
    final Color borderColor;
    final Color badgeColor;
    final Color rankTextColor;
    final List<Color>? gradientColors;
    final IconData? podiumIcon;

    switch (rank) {
      case 1:
        borderColor = LeaderboardScreen._gold;
        badgeColor = LeaderboardScreen._gold;
        rankTextColor = LeaderboardScreen._bgDark;
        gradientColors = [
          LeaderboardScreen._gold.withValues(alpha: 0.16),
          LeaderboardScreen._cardDark,
        ];
        podiumIcon = Icons.workspace_premium_rounded;
      case 2:
        borderColor = LeaderboardScreen._silver;
        badgeColor = LeaderboardScreen._silver;
        rankTextColor = LeaderboardScreen._bgDark;
        gradientColors = [
          LeaderboardScreen._silver.withValues(alpha: 0.12),
          LeaderboardScreen._cardDark,
        ];
        podiumIcon = Icons.emoji_events_rounded;
      case 3:
        borderColor = LeaderboardScreen._bronze;
        badgeColor = LeaderboardScreen._bronze;
        rankTextColor = Colors.white;
        gradientColors = [
          LeaderboardScreen._bronze.withValues(alpha: 0.14),
          LeaderboardScreen._cardDark,
        ];
        podiumIcon = Icons.emoji_events_outlined;
      default:
        borderColor = isCurrentPlayer
            ? LeaderboardScreen._skyBlue
            : LeaderboardScreen._borderSlate;
        badgeColor = const Color(0xFF0F172A);
        rankTextColor = const Color(0xFF94A3B8);
        gradientColors = null;
        podiumIcon = null;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: gradientColors == null ? LeaderboardScreen._cardDark : null,
        gradient: gradientColors != null
            ? LinearGradient(
                colors: gradientColors,
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              )
            : null,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor,
          width: rank <= 3 ? 1.8 : 1.1,
        ),
        boxShadow: rank == 1
            ? [
                BoxShadow(
                  color: LeaderboardScreen._gold.withValues(alpha: 0.18),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: podiumIcon != null && rank == 1
                ? Icon(podiumIcon, color: rankTextColor, size: 22)
                : Text(
                    '#$rank',
                    style: TextStyle(
                      color: rankTextColor,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: rank <= 3 ? 16 : 15,
                          fontWeight:
                              rank <= 3 ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ),
                    if (isCurrentPlayer) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: LeaderboardScreen._skyBlue.withValues(
                            alpha: 0.2,
                          ),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: LeaderboardScreen._skyBlue.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                        child: const Text(
                          'YOU',
                          style: TextStyle(
                            color: LeaderboardScreen._skyBlue,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (rank <= 3)
                  Text(
                    rank == 1
                        ? '1st Place • Gift Tier #1'
                        : rank == 2
                        ? '2nd Place • Gift Tier #2'
                        : '3rd Place • Gift Tier #3',
                    style: TextStyle(
                      color: borderColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (podiumIcon != null && rank > 1) ...[
                Icon(podiumIcon, color: borderColor, size: 18),
                const SizedBox(width: 6),
              ],
              Text(
                '$score',
                style: TextStyle(
                  color: rank == 1
                      ? LeaderboardScreen._gold
                      : LeaderboardScreen._skyBlue,
                  fontSize: rank <= 3 ? 22 : 19,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
