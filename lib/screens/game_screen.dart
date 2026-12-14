import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../services/leaderboard_service.dart';
import '../services/sound_service.dart';
import '../widgets/psyduck_sprite.dart';
import 'leaderboard_screen.dart';

const Color _gameBgDark = Color(0xFF0F172A);
const Color _gameCardDark = Color(0xFF1E293B);
const Color _gameBorderSlate = Color(0xFF334155);
const Color _gameSkyBlue = Color(0xFF38BDF8);
const Color _gameAmber = Color(0xFFFACC15);

enum _GameState { ready, playing, gameOver }

enum _SaveStatus { idle, saving, saved, offline }

class _BonusOrb {
  _BonusOrb({
    required this.offsetY,
  });

  /// Vertical offset relative to the pillar's gap center.
  final double offsetY;
  bool collected = false;
}

class _PillarPair {
  _PillarPair({
    required this.x,
    required this.baseGapCenterY,
    required this.gapHeight,
    required this.label,
    required this.accentColor,
    required this.oscillationPhase,
    required this.oscillationAmplitude,
    this.orb,
  });

  double x;
  final double baseGapCenterY;
  final double gapHeight;
  final String label;
  final Color accentColor;
  final double oscillationPhase;
  final double oscillationAmplitude;
  final _BonusOrb? orb;
  bool passed = false;
}

class _FloatingBonusText {
  _FloatingBonusText({
    required this.x,
    required this.y,
    required this.text,
  });

  double x;
  double y;
  final String text;
  double age = 0.0;
}

/// Core 60fps Flappy Psyduck gameplay screen with progressive difficulty,
/// hackathon-themed obstacles, +3 bonus orbs, sound effects, and Game Over overlay.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.playerName,
  });

  final String playerName;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  static const Color _bgDark = Color(0xFF0F172A);
  static const Color _cardDark = Color(0xFF1E293B);
  static const Color _borderSlate = Color(0xFF334155);
  static const Color _skyBlue = Color(0xFF38BDF8);
  static const Color _amber = Color(0xFFFACC15);

  static const List<({String label, Color color})> _pillarThemes = [
    (label: '404', color: Color(0xFFEF4444)),
    (label: 'BUG', color: Color(0xFFFACC15)),
    (label: 'MERGE CONFLICT', color: Color(0xFFF97316)),
    (label: '500', color: Color(0xFFA855F7)),
    (label: 'SYNTAX ERR', color: Color(0xFF38BDF8)),
    (label: 'PROD DOWN', color: Color(0xFFF43F5E)),
  ];

  final math.Random _random = math.Random();

  late final Ticker _ticker;
  Duration? _lastTickElapsed;

  _GameState _gameState = _GameState.ready;
  _SaveStatus _saveStatus = _SaveStatus.idle;
  bool _isNewSessionBest = false;

  double _playWidth = 0;
  double _playHeight = 0;
  bool _layoutInitialized = false;

  // Bird state
  double _birdY = 0;
  double _velocityY = 0;
  double _readyBobTime = 0;

  // World & progression state
  double _elapsedSeconds = 0;
  double _groundScrollOffset = 0;
  double _oscillationRamp = 0;
  int _score = 0;
  int _themeCursor = 0;

  final List<_PillarPair> _pillars = <_PillarPair>[];
  final List<_FloatingBonusText> _floatingTexts = <_FloatingBonusText>[];

  // Responsive metrics derived from viewport size
  double get _groundHeight => (_playHeight * 0.11).clamp(58.0, 88.0);
  double get _groundTopY => _playHeight - _groundHeight;
  double get _birdSize => (_playHeight * 0.084).clamp(44.0, 62.0);
  double get _birdX => _playWidth * 0.25;
  double get _hitboxRadius => _birdSize * 0.33;
  double get _pillarWidth => (_playWidth * 0.18).clamp(58.0, 84.0);
  double get _pillarSpacing => (_playWidth * 0.62).clamp(215.0, 290.0);
  double get _gravity => _playHeight * 1.95;
  double get _jumpVelocity => -_playHeight * 0.62;
  double get _baseScrollSpeed => (_playWidth * 0.42).clamp(155.0, 225.0);
  double get _orbRadius => (_birdSize * 0.27).clamp(13.0, 18.0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _initLayoutIfNeeded(double width, double height) {
    final sizeChanged =
        (width - _playWidth).abs() > 1.0 || (height - _playHeight).abs() > 1.0;
    if (_layoutInitialized && !sizeChanged) {
      return;
    }

    _playWidth = width;
    _playHeight = height;

    if (!_layoutInitialized || _gameState == _GameState.ready) {
      _birdY = _groundTopY * 0.46;
      _velocityY = 0;
    } else {
      _birdY = _birdY.clamp(_hitboxRadius, _groundTopY - _hitboxRadius);
    }
    _layoutInitialized = true;
  }

  void _onTick(Duration elapsed) {
    if (!_layoutInitialized || _playWidth <= 0 || _playHeight <= 0) {
      _lastTickElapsed = elapsed;
      return;
    }

    final previous = _lastTickElapsed;
    _lastTickElapsed = elapsed;
    if (previous == null) {
      return;
    }

    final rawDt = (elapsed - previous).inMicroseconds / 1000000.0;
    final dt = rawDt.clamp(0.0, 0.033);
    if (dt <= 0) {
      return;
    }

    if (_gameState == _GameState.ready) {
      _readyBobTime += dt;
      _groundScrollOffset = (_groundScrollOffset + _baseScrollSpeed * 0.45 * dt) % 48.0;
      setState(() {
        _birdY = _groundTopY * 0.46 + math.sin(_readyBobTime * 4.2) * 10.0;
        _velocityY = math.cos(_readyBobTime * 4.2) < 0 ? -120.0 : 80.0;
      });
      return;
    }

    if (_gameState != _GameState.playing) {
      return;
    }

    _elapsedSeconds += dt;
    if (_score >= 10 && _oscillationRamp < 1.0) {
      _oscillationRamp = (_oscillationRamp + dt * 0.85).clamp(0.0, 1.0);
    }

    final speedMultiplier = _score >= 10
        ? 1.0 + ((_score - 9).clamp(0, 30) * 0.018)
        : 1.0;
    final currentSpeed = _baseScrollSpeed * speedMultiplier;

    _groundScrollOffset = (_groundScrollOffset + currentSpeed * dt) % 48.0;

    // Bird physics
    _velocityY += _gravity * dt;
    _birdY += _velocityY * dt;
    if (_birdY < _hitboxRadius) {
      _birdY = _hitboxRadius;
      if (_velocityY < 0) {
        _velocityY = 0;
      }
    }

    // Move pillars & check scoring/orbs
    for (final pillar in _pillars) {
      pillar.x -= currentSpeed * dt;

      if (!pillar.passed && pillar.x + _pillarWidth < _birdX) {
        pillar.passed = true;
        _awardPoints(1);
      }

      final orb = pillar.orb;
      if (orb != null && !orb.collected) {
        final gapCenterY = _effectiveGapCenterY(pillar);
        final orbX = pillar.x + _pillarWidth * 0.5;
        final orbY = gapCenterY + orb.offsetY;
        final dx = _birdX - orbX;
        final dy = _birdY - orbY;
        final hitDist = _hitboxRadius + _orbRadius;
        if (dx * dx + dy * dy <= hitDist * hitDist) {
          orb.collected = true;
          _awardPoints(3);
          _floatingTexts.add(
            _FloatingBonusText(
              x: orbX,
              y: orbY - 10,
              text: '+3',
            ),
          );
        }
      }
    }

    // Remove pillars that scrolled off-screen left
    _pillars.removeWhere((p) => p.x + _pillarWidth < -40);

    // Spawn upcoming pillars
    if (_pillars.isEmpty) {
      _spawnPillar(startX: _playWidth + 40);
    } else {
      final rightmostX = _pillars.last.x;
      if (rightmostX < _playWidth - _pillarSpacing + 80) {
        _spawnPillar(startX: rightmostX + _pillarSpacing);
      }
    }

    // Update floating +3 text animations
    for (final item in _floatingTexts) {
      item.age += dt;
      item.y -= 52.0 * dt;
    }
    _floatingTexts.removeWhere((item) => item.age >= 0.85);

    // Check collisions (ground & pillars)
    if (_birdY + _hitboxRadius >= _groundTopY) {
      _birdY = _groundTopY - _hitboxRadius;
      _triggerGameOver();
      return;
    }

    for (final pillar in _pillars) {
      final gapCenterY = _effectiveGapCenterY(pillar);
      final gapTop = gapCenterY - pillar.gapHeight * 0.5;
      final gapBottom = gapCenterY + pillar.gapHeight * 0.5;

      final topRect = Rect.fromLTRB(
        pillar.x,
        -240,
        pillar.x + _pillarWidth,
        gapTop,
      );
      final bottomRect = Rect.fromLTRB(
        pillar.x,
        gapBottom,
        pillar.x + _pillarWidth,
        _groundTopY,
      );

      if (_circleIntersectsRect(_birdX, _birdY, _hitboxRadius, topRect) ||
          _circleIntersectsRect(_birdX, _birdY, _hitboxRadius, bottomRect)) {
        _triggerGameOver();
        return;
      }
    }

    setState(() {});
  }

  double _effectiveGapCenterY(_PillarPair pillar) {
    if (_score < 10 || _oscillationRamp <= 0 || pillar.oscillationAmplitude <= 0) {
      return pillar.baseGapCenterY;
    }
    final rawOffset =
        math.sin(_elapsedSeconds * 2.1 + pillar.oscillationPhase) *
        pillar.oscillationAmplitude *
        _oscillationRamp;
    final topSafe = 76.0 + pillar.gapHeight * 0.5;
    final bottomSafe = _groundTopY - 46.0 - pillar.gapHeight * 0.5;
    return (pillar.baseGapCenterY + rawOffset).clamp(topSafe, bottomSafe);
  }

  bool _circleIntersectsRect(
    double cx,
    double cy,
    double radius,
    Rect rect,
  ) {
    final closestX = cx.clamp(rect.left, rect.right);
    final closestY = cy.clamp(rect.top, rect.bottom);
    final dx = cx - closestX;
    final dy = cy - closestY;
    return (dx * dx + dy * dy) < (radius * radius);
  }

  void _spawnPillar({required double startX}) {
    final baseGap = (_playHeight * 0.245).clamp(158.0, 215.0);
    final gapReduction = _score >= 12 ? ((_score - 11) * 1.1).clamp(0.0, 22.0) : 0.0;
    final gapHeight = math.max(146.0, baseGap - gapReduction);

    final minCenterY = 92.0 + gapHeight * 0.5;
    final maxCenterY = math.max(
      minCenterY + 10,
      _groundTopY - 64.0 - gapHeight * 0.5,
    );

    final baseGapCenterY =
        minCenterY + _random.nextDouble() * (maxCenterY - minCenterY);

    final theme = _pillarThemes[_themeCursor % _pillarThemes.length];
    _themeCursor++;

    // Spawn occasional +3 bonus orbs near the upper or lower edge of gaps.
    _BonusOrb? orb;
    if (_random.nextDouble() < 0.48) {
      final placeUpper = _random.nextBool();
      final offsetMagnitude = gapHeight * 0.28;
      orb = _BonusOrb(
        offsetY: placeUpper ? -offsetMagnitude : offsetMagnitude,
      );
    }

    final amplitude = (_playHeight * 0.065).clamp(24.0, 48.0);
    _pillars.add(
      _PillarPair(
        x: startX,
        baseGapCenterY: baseGapCenterY,
        gapHeight: gapHeight,
        label: theme.label,
        accentColor: theme.color,
        oscillationPhase: _random.nextDouble() * math.pi * 2,
        oscillationAmplitude: amplitude,
        orb: orb,
      ),
    );
  }

  void _awardPoints(int points) {
    _score += points;
    HapticFeedback.selectionClick();
    SoundService.instance.playScore();
  }

  void _handleTap() {
    if (_gameState == _GameState.gameOver || !_layoutInitialized) {
      return;
    }

    if (_gameState == _GameState.ready) {
      _gameState = _GameState.playing;
      _pillars.clear();
      _floatingTexts.clear();
      _spawnPillar(startX: _playWidth + 90);
    }

    _velocityY = _jumpVelocity;
    HapticFeedback.lightImpact();
    SoundService.instance.playFlap();
    setState(() {});
  }

  void _triggerGameOver() {
    if (_gameState == _GameState.gameOver) {
      return;
    }
    _gameState = _GameState.gameOver;
    _ticker.stop();

    HapticFeedback.heavyImpact();
    SoundService.instance.playCrash();

    _isNewSessionBest = LeaderboardService.instance.recordSessionBest(_score);
    _saveStatus = LeaderboardService.instance.isFirebaseReady
        ? _SaveStatus.saving
        : _SaveStatus.offline;

    setState(() {});
    _autoSaveScore();
  }

  Future<void> _autoSaveScore() async {
    if (!LeaderboardService.instance.isFirebaseReady) {
      return;
    }
    final saved = await LeaderboardService.instance.submitScore(
      name: widget.playerName,
      score: _score,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _saveStatus = saved ? _SaveStatus.saved : _SaveStatus.offline;
    });
  }

  void _playAgain() {
    _pillars.clear();
    _floatingTexts.clear();
    _score = 0;
    _elapsedSeconds = 0;
    _oscillationRamp = 0;
    _readyBobTime = 0;
    _isNewSessionBest = false;
    _saveStatus = _SaveStatus.idle;
    _birdY = _groundTopY * 0.46;
    _velocityY = 0;
    _gameState = _GameState.ready;
    _lastTickElapsed = null;
    if (!_ticker.isActive) {
      _ticker.start();
    }
    setState(() {});
  }

  void _openLeaderboard() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LeaderboardScreen(
          currentPlayerName: widget.playerName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgDark,
      body: LayoutBuilder(
        builder: (context, constraints) {
          _initLayoutIfNeeded(constraints.maxWidth, constraints.maxHeight);

          return Stack(
            fit: StackFit.expand,
            children: [
              // Playfield touch layer (0ms pointer-down latency, separate from mute button)
              Positioned.fill(
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (_) => _handleTap(),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Sky & parallax stars
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _GameBackgroundPainter(
                            elapsedSeconds: _elapsedSeconds,
                            isOscillatingPhase: _score >= 10,
                          ),
                        ),
                      ),

                      // Hackathon-themed pillars & +3 bonus orbs
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _ObstaclesAndOrbsPainter(
                            pillars: _pillars,
                            pillarWidth: _pillarWidth,
                            groundTopY: _groundTopY,
                            orbRadius: _orbRadius,
                            elapsedSeconds: _elapsedSeconds,
                            gapCenterResolver: _effectiveGapCenterY,
                          ),
                        ),
                      ),

                      // Ground horizon bar
                      Positioned(
                        left: 0,
                        right: 0,
                        top: _groundTopY,
                        height: _groundHeight,
                        child: CustomPaint(
                          painter: _GroundPainter(
                            scrollOffset: _groundScrollOffset,
                          ),
                        ),
                      ),

                      // Psyduck character
                      Positioned(
                        left: _birdX - _birdSize * 0.5,
                        top: _birdY - _birdSize * 0.5,
                        child: PsyduckSprite(
                          size: _birdSize,
                          velocity: _velocityY,
                          isGameOver: _gameState == _GameState.gameOver,
                        ),
                      ),

                      // Floating "+3" popups
                      for (final item in _floatingTexts)
                        Positioned(
                          left: item.x - 18,
                          top: item.y - 14,
                          child: Opacity(
                            opacity: (1.0 - (item.age / 0.85)).clamp(0.0, 1.0),
                            child: Text(
                              item.text,
                              style: const TextStyle(
                                color: _amber,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                shadows: [
                                  Shadow(
                                    color: Colors.black,
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                      // Pre-first-tap prompt
                      if (_gameState == _GameState.ready) _buildReadyPrompt(),
                    ],
                  ),
                ),
              ),

              // Safe-area top HUD (player pill, live score, mute/unmute toggle)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                      // Player & Session Best badge
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _cardDark.withValues(alpha: 0.88),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: _borderSlate),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.playerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'BEST ${LeaderboardService.instance.sessionBestScore}',
                                style: const TextStyle(
                                  color: _amber,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const Spacer(),

                      // Live score counter at top center
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _cardDark.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: _score >= 10
                                    ? _amber.withValues(alpha: 0.7)
                                    : _skyBlue.withValues(alpha: 0.55),
                                width: 1.5,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x55000000),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            child: Text(
                              '$_score',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.w900,
                                height: 1.1,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          if (_score >= 10 && _gameState == _GameState.playing)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: _amber.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: _amber.withValues(alpha: 0.6),
                                  ),
                                ),
                                child: const Text(
                                  'TURBO WAVE',
                                  style: TextStyle(
                                    color: _amber,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),

                      const Spacer(),

                      // Mute / Unmute toggle in top-right corner
                      ValueListenableBuilder<bool>(
                        valueListenable: SoundService.instance.isMutedNotifier,
                        builder: (context, isMuted, _) {
                          return IconButton(
                            onPressed: SoundService.instance.toggleMute,
                            tooltip: isMuted ? 'Unmute sounds' : 'Mute sounds',
                            style: IconButton.styleFrom(
                              backgroundColor: _cardDark.withValues(alpha: 0.9),
                              foregroundColor: isMuted
                                  ? const Color(0xFF94A3B8)
                                  : _amber,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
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
              ),
              ),

              // Game Over Overlay
              if (_gameState == _GameState.gameOver) _buildGameOverOverlay(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildReadyPrompt() {
    return IgnorePointer(
      child: Center(
        child: Padding(
          padding: EdgeInsets.only(top: _playHeight * 0.24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: _cardDark.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _skyBlue.withValues(alpha: 0.65),
                    width: 1.5,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 18,
                    ),
                  ],
                ),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'TAP ANYWHERE TO FLY',
                      style: TextStyle(
                        color: _amber,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Grab glowing +3 orbs for bonus points',
                      style: TextStyle(
                        color: Color(0xFFCBD5E1),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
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

  Widget _buildGameOverOverlay() {
    final sessionBest = LeaderboardService.instance.sessionBestScore;

    final String saveMessage;
    final Color saveColor;
    final IconData saveIcon;
    switch (_saveStatus) {
      case _SaveStatus.saving:
        saveMessage = 'Saving score to Live Leaderboard...';
        saveColor = _skyBlue;
        saveIcon = Icons.cloud_upload_outlined;
      case _SaveStatus.saved:
        saveMessage = 'Score saved to Live Leaderboard!';
        saveColor = const Color(0xFF4ADE80);
        saveIcon = Icons.cloud_done_rounded;
      case _SaveStatus.offline:
        saveMessage = 'Saved locally (Firebase offline/unconfigured)';
        saveColor = const Color(0xFF94A3B8);
        saveIcon = Icons.cloud_off_rounded;
      case _SaveStatus.idle:
        saveMessage = '';
        saveColor = const Color(0xFF94A3B8);
        saveIcon = Icons.info_outline;
    }

    return Positioned.fill(
      child: Container(
        color: const Color(0xB30F172A),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: _cardDark,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: _isNewSessionBest
                          ? _amber
                          : _borderSlate,
                      width: _isNewSessionBest ? 2.0 : 1.4,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x80000000),
                        blurRadius: 28,
                        offset: Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const PsyduckSprite(
                        size: 76,
                        isGameOver: true,
                        tiltEnabled: false,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'GAME OVER',
                        style: TextStyle(
                          color: Color(0xFFEF4444),
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.4,
                        ),
                      ),
                      if (_isNewSessionBest && _score > 0) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _amber.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: _amber.withValues(alpha: 0.7),
                            ),
                          ),
                          child: const Text(
                            'NEW SESSION BEST!',
                            style: TextStyle(
                              color: _amber,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.9,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _ScoreBox(
                              label: 'SCORE',
                              value: '$_score',
                              valueColor: _skyBlue,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _ScoreBox(
                              label: 'SESSION BEST',
                              value: '$sessionBest',
                              valueColor: _amber,
                            ),
                          ),
                        ],
                      ),
                      if (saveMessage.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(saveIcon, size: 16, color: saveColor),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                saveMessage,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: saveColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _playAgain,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _amber,
                            foregroundColor: _bgDark,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 0,
                          ),
                          icon: const Icon(Icons.replay_rounded),
                          label: const Text(
                            'Play Again',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _openLeaderboard,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _skyBlue,
                            side: const BorderSide(
                              color: _borderSlate,
                              width: 1.4,
                            ),
                            backgroundColor: _bgDark.withValues(alpha: 0.65),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.leaderboard_rounded),
                          label: const Text(
                            'Leaderboard',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF94A3B8),
                        ),
                        child: const Text('Switch Player'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreBox extends StatelessWidget {
  const _ScoreBox({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: _gameBgDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _gameBorderSlate),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontSize: 30,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _GameBackgroundPainter extends CustomPainter {
  _GameBackgroundPainter({
    required this.elapsedSeconds,
    required this.isOscillatingPhase,
  });

  final double elapsedSeconds;
  final bool isOscillatingPhase;

  @override
  void paint(Canvas canvas, Size size) {
    final bgGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        const Color(0xFF090F1E),
        _gameBgDark,
        isOscillatingPhase
            ? const Color(0xFF172554)
            : const Color(0xFF13203A),
      ],
    );

    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = bgGradient.createShader(Offset.zero & size),
    );

    // Subtle parallax stars
    final starPaint = Paint()..color = const Color(0xFF38BDF8);
    for (int i = 0; i < 26; i++) {
      final speed = (i % 3 + 1) * 9.0;
      final baseX = ((i * 73.0) - elapsedSeconds * speed) % size.width;
      final x = baseX < 0 ? baseX + size.width : baseX;
      final y = ((i * 59.0) % (size.height * 0.82)) + 16.0;
      final radius = (i % 3 == 0) ? 1.8 : 1.1;
      starPaint.color = const Color(0xFF94A3B8).withValues(
        alpha: (i % 2 == 0) ? 0.35 : 0.18,
      );
      canvas.drawCircle(Offset(x, y), radius, starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _GameBackgroundPainter oldDelegate) {
    return oldDelegate.elapsedSeconds != elapsedSeconds ||
        oldDelegate.isOscillatingPhase != isOscillatingPhase;
  }
}

class _ObstaclesAndOrbsPainter extends CustomPainter {
  _ObstaclesAndOrbsPainter({
    required this.pillars,
    required this.pillarWidth,
    required this.groundTopY,
    required this.orbRadius,
    required this.elapsedSeconds,
    required this.gapCenterResolver,
  });

  final List<_PillarPair> pillars;
  final double pillarWidth;
  final double groundTopY;
  final double orbRadius;
  final double elapsedSeconds;
  final double Function(_PillarPair) gapCenterResolver;

  @override
  void paint(Canvas canvas, Size size) {
    for (final pillar in pillars) {
      final gapCenterY = gapCenterResolver(pillar);
      final gapTop = gapCenterY - pillar.gapHeight * 0.5;
      final gapBottom = gapCenterY + pillar.gapHeight * 0.5;

      // Top pillar
      if (gapTop > 0) {
        _drawPillarSegment(
          canvas,
          rect: Rect.fromLTRB(pillar.x, -8, pillar.x + pillarWidth, gapTop),
          capAtBottom: true,
          label: pillar.label,
          accentColor: pillar.accentColor,
        );
      }

      // Bottom pillar
      if (gapBottom < groundTopY) {
        _drawPillarSegment(
          canvas,
          rect: Rect.fromLTRB(
            pillar.x,
            gapBottom,
            pillar.x + pillarWidth,
            groundTopY,
          ),
          capAtBottom: false,
          label: pillar.label,
          accentColor: pillar.accentColor,
        );
      }

      // Bonus "+3" glowing orb
      final orb = pillar.orb;
      if (orb != null && !orb.collected) {
        _drawBonusOrb(
          canvas,
          center: Offset(pillar.x + pillarWidth * 0.5, gapCenterY + orb.offsetY),
        );
      }
    }
  }

  void _drawPillarSegment(
    Canvas canvas, {
    required Rect rect,
    required bool capAtBottom,
    required String label,
    required Color accentColor,
  }) {
    final bodyPaint = Paint()..color = _gameCardDark;
    final borderPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final bodyRRect = RRect.fromRectAndRadius(rect, const Radius.circular(6));
    canvas.drawRRect(bodyRRect, bodyPaint);

    // Subtle vertical inner sheen
    final sheenRect = Rect.fromLTWH(
      rect.left + 6,
      rect.top,
      rect.width * 0.18,
      rect.height,
    );
    canvas.drawRect(
      sheenRect,
      Paint()..color = Colors.white.withValues(alpha: 0.05),
    );
    canvas.drawRRect(bodyRRect, borderPaint);

    // Glowing cap near the gap opening
    const capHeight = 16.0;
    final capRect = capAtBottom
        ? Rect.fromLTWH(
            rect.left - 4,
            rect.bottom - capHeight,
            rect.width + 8,
            capHeight,
          )
        : Rect.fromLTWH(
            rect.left - 4,
            rect.top,
            rect.width + 8,
            capHeight,
          );

    final capRRect = RRect.fromRectAndRadius(capRect, const Radius.circular(6));
    canvas.drawRRect(capRRect, Paint()..color = const Color(0xFF0F172A));
    canvas.drawRRect(
      capRRect,
      Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );

    // Hackathon error/bug badge inside the pillar if tall enough
    if (rect.height > 72) {
      final badgeY = capAtBottom ? rect.bottom - 42 : rect.top + 38;
      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: accentColor,
            fontSize: label.length > 6 ? 8.5 : 11.0,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.5,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        maxLines: 2,
      )..layout(maxWidth: rect.width - 10);

      textPainter.paint(
        canvas,
        Offset(
          rect.center.dx - textPainter.width * 0.5,
          badgeY - textPainter.height * 0.5,
        ),
      );
    }
  }

  void _drawBonusOrb(Canvas canvas, {required Offset center}) {
    final pulse = 1.0 + 0.12 * math.sin(elapsedSeconds * 6.5);
    final haloRadius = orbRadius * 1.55 * pulse;

    // Outer cyan-amber aura
    canvas.drawCircle(
      center,
      haloRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _gameAmber.withValues(alpha: 0.45),
            _gameSkyBlue.withValues(alpha: 0.16),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: haloRadius)),
    );

    // Core golden orb
    canvas.drawCircle(
      center,
      orbRadius,
      Paint()..color = _gameAmber,
    );
    canvas.drawCircle(
      center,
      orbRadius,
      Paint()
        ..color = const Color(0xFFFEF08A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Crisp "+3" label inside orb
    final textPainter = TextPainter(
      text: const TextSpan(
        text: '+3',
        style: TextStyle(
          color: _gameBgDark,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    textPainter.paint(
      canvas,
      Offset(
        center.dx - textPainter.width * 0.5,
        center.dy - textPainter.height * 0.5,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _ObstaclesAndOrbsPainter oldDelegate) => true;
}

class _GroundPainter extends CustomPainter {
  _GroundPainter({required this.scrollOffset});

  final double scrollOffset;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF090F1E),
    );

    // Neon horizon line
    canvas.drawLine(
      Offset.zero,
      Offset(size.width, 0),
      Paint()
        ..color = _gameSkyBlue
        ..strokeWidth = 3.0,
    );

    // Scrolling diagonal arcade ticks
    final stripePaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeWidth = 8.0;

    for (double x = -48 - scrollOffset; x < size.width + 48; x += 48) {
      canvas.drawLine(
        Offset(x, 6),
        Offset(x - 18, size.height),
        stripePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GroundPainter oldDelegate) {
    return oldDelegate.scrollOffset != scrollOffset;
  }
}
