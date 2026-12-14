import 'package:flutter/material.dart';

import '../services/leaderboard_service.dart';
import '../services/sound_service.dart';
import '../widgets/psyduck_sprite.dart';
import 'game_screen.dart';
import 'leaderboard_screen.dart';

const Color _entryBgDark = Color(0xFF0F172A);
const Color _entryCardDark = Color(0xFF1E293B);
const Color _entryBorderSlate = Color(0xFF334155);
const Color _entrySkyBlue = Color(0xFF38BDF8);
const Color _entryAmber = Color(0xFFFACC15);

/// Player entry screen where attendees enter their name to play or check
/// the live hackathon leaderboard.
class EntryScreen extends StatefulWidget {
  const EntryScreen({super.key});

  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _nameController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final AnimationController _floatController;

  static const Color _bgDark = _entryBgDark;
  static const Color _cardDark = _entryCardDark;
  static const Color _borderSlate = _entryBorderSlate;
  static const Color _skyBlue = _entrySkyBlue;
  static const Color _amber = _entryAmber;

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _floatController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _startGame() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final playerName = _nameController.text.trim();
    FocusScope.of(context).unfocus();

    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => GameScreen(playerName: playerName),
          ),
        )
        .then((_) {
          if (mounted) {
            setState(() {});
          }
        });
  }

  void _openLeaderboard() {
    FocusScope.of(context).unfocus();
    final currentName = _nameController.text.trim();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LeaderboardScreen(
          currentPlayerName: currentName.isEmpty ? null : currentName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sessionBest = LeaderboardService.instance.sessionBestScore;

    return Scaffold(
      backgroundColor: _bgDark,
      body: Stack(
        children: [
          // Subtle arcade grid & atmospheric glow backdrop
          Positioned.fill(
            child: CustomPaint(painter: _ArcadeBackdropPainter()),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 16, 4),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _cardDark,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: _skyBlue.withValues(alpha: 0.45),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.bolt_rounded,
                              color: _amber,
                              size: 16,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'HACKATHON ARCADE',
                              style: TextStyle(
                                color: _skyBlue,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      ValueListenableBuilder<bool>(
                        valueListenable: SoundService.instance.isMutedNotifier,
                        builder: (context, isMuted, _) {
                          return IconButton(
                            onPressed: SoundService.instance.toggleMute,
                            tooltip: isMuted ? 'Unmute sounds' : 'Mute sounds',
                            style: IconButton.styleFrom(
                              backgroundColor: _cardDark,
                              foregroundColor: isMuted
                                  ? const Color(0xFF94A3B8)
                                  : _amber,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(color: _borderSlate),
                              ),
                            ),
                            icon: Icon(
                              isMuted
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 16,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedBuilder(
                              animation: _floatController,
                              builder: (context, child) {
                                final t = _floatController.value;
                                final dy = (t - 0.5) * 14;
                                final velocity = t < 0.5 ? -220.0 : 120.0;
                                return Transform.translate(
                                  offset: Offset(0, dy),
                                  child: PsyduckSprite(
                                    size: 116,
                                    velocity: velocity,
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'FLAPPY PSYDUCK',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _amber,
                                fontSize: 34,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.4,
                                height: 1.05,
                                shadows: [
                                  Shadow(
                                    color: Color(0x66FACC15),
                                    blurRadius: 18,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Dodge bugs & merge conflicts, climb the live board, and win organizer prizes!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 14,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 22),
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: _cardDark,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(color: _borderSlate),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x40000000),
                                    blurRadius: 24,
                                    offset: Offset(0, 12),
                                  ),
                                ],
                              ),
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const Text(
                                      'PLAYER NAME',
                                      style: TextStyle(
                                        color: _skyBlue,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.2,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextFormField(
                                      controller: _nameController,
                                      textInputAction: TextInputAction.done,
                                      textCapitalization:
                                          TextCapitalization.words,
                                      maxLength: 24,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: 'Enter your name or handle',
                                        hintStyle: const TextStyle(
                                          color: Color(0xFF64748B),
                                        ),
                                        counterText: '',
                                        prefixIcon: const Icon(
                                          Icons.person_rounded,
                                          color: _amber,
                                        ),
                                        filled: true,
                                        fillColor: _bgDark,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 15,
                                        ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          borderSide: const BorderSide(
                                            color: _borderSlate,
                                          ),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          borderSide: const BorderSide(
                                            color: _borderSlate,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          borderSide: const BorderSide(
                                            color: _skyBlue,
                                            width: 1.8,
                                          ),
                                        ),
                                      ),
                                      validator: (value) {
                                        if (value == null ||
                                            value.trim().isEmpty) {
                                          return 'Please enter your name to play';
                                        }
                                        return null;
                                      },
                                      onFieldSubmitted: (_) => _startGame(),
                                    ),
                                    const SizedBox(height: 16),
                                    ElevatedButton(
                                      onPressed: _startGame,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: _amber,
                                        foregroundColor: _bgDark,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 16,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                        elevation: 0,
                                      ),
                                      child: const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.play_arrow_rounded,
                                            size: 24,
                                          ),
                                          SizedBox(width: 6),
                                          Text(
                                            'TAP TO PLAY',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 1.1,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    OutlinedButton.icon(
                                      onPressed: _openLeaderboard,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: _skyBlue,
                                        side: const BorderSide(
                                          color: _borderSlate,
                                          width: 1.4,
                                        ),
                                        backgroundColor: _bgDark.withValues(
                                          alpha: 0.6,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.leaderboard_rounded,
                                      ),
                                      label: const Text(
                                        'Live Leaderboard',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                const _FeatureChip(
                                  icon: Icons.auto_awesome_rounded,
                                  color: _amber,
                                  label: '+3 Bonus Orbs',
                                ),
                                const _FeatureChip(
                                  icon: Icons.waves_rounded,
                                  color: _skyBlue,
                                  label: 'Moving Pillars @ 10+',
                                ),
                                if (sessionBest > 0)
                                  _FeatureChip(
                                    icon: Icons.emoji_events_rounded,
                                    color: const Color(0xFF4ADE80),
                                    label: 'Session Best: $sessionBest',
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  const _FeatureChip({
    required this.icon,
    required this.color,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: _entryCardDark,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _entryBorderSlate),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFFCBD5E1),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ArcadeBackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFF1E293B).withValues(alpha: 0.45)
      ..strokeWidth = 1.0;

    const spacing = 36.0;
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF38BDF8).withValues(alpha: 0.14),
          Colors.transparent,
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.5, size.height * 0.28),
          radius: size.width * 0.65,
        ),
      );
    canvas.drawRect(Offset.zero & size, glowPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
