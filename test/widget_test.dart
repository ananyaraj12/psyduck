import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:psyduck/main.dart';
import 'package:psyduck/screens/game_screen.dart';
import 'package:psyduck/screens/leaderboard_screen.dart';
import 'package:psyduck/services/leaderboard_service.dart';
import 'package:psyduck/services/sound_service.dart';
import 'package:psyduck/widgets/psyduck_sprite.dart';

void main() {
  testWidgets('Entry screen validates name and launches gameplay', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const FlappyPsyduckApp());

    expect(find.text('FLAPPY PSYDUCK'), findsOneWidget);
    expect(find.text('TAP TO PLAY'), findsOneWidget);
    expect(find.text('Live Leaderboard'), findsOneWidget);

    // Tapping play without entering a name stays on EntryScreen & shows error.
    await tester.tap(find.text('TAP TO PLAY'));
    await tester.pump();
    expect(find.text('Please enter your name to play'), findsOneWidget);

    // Enter player name and tap play.
    await tester.enterText(find.byType(TextFormField), 'Misty');
    await tester.tap(find.text('TAP TO PLAY'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.text('TAP ANYWHERE TO FLY'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(GameScreen),
        matching: find.text('Misty'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Sound mute toggle updates SoundService state', (
    WidgetTester tester,
  ) async {
    SoundService.instance.isMuted = false;

    await tester.pumpWidget(const FlappyPsyduckApp());
    expect(SoundService.instance.isMuted, isFalse);

    await tester.tap(find.byIcon(Icons.volume_up_rounded));
    await tester.pump();

    expect(SoundService.instance.isMuted, isTrue);
    expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
  });

  testWidgets('GameScreen starts on tap, handles game over, and restarts', (
    WidgetTester tester,
  ) async {
    LeaderboardService.instance.isFirebaseReady = false;
    await tester.pumpWidget(
      const MaterialApp(home: GameScreen(playerName: 'Brock')),
    );
    await tester.pump();

    expect(find.text('TAP ANYWHERE TO FLY'), findsOneWidget);

    // First tap starts gameplay and dismisses the ready prompt.
    await tester.tapAt(const Offset(180, 300));
    await tester.pump();
    expect(find.text('TAP ANYWHERE TO FLY'), findsNothing);

    // Advance frames until Psyduck falls onto the ground.
    for (int i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (find.text('GAME OVER').evaluate().isNotEmpty) {
        break;
      }
    }

    expect(find.text('GAME OVER'), findsOneWidget);
    expect(find.text('Play Again'), findsOneWidget);
    expect(find.text('Leaderboard'), findsOneWidget);

    // Tapping Play Again restarts immediately to the ready state.
    await tester.tap(find.text('Play Again'));
    await tester.pump();
    expect(find.text('GAME OVER'), findsNothing);
    expect(find.text('TAP ANYWHERE TO FLY'), findsOneWidget);
  });

  testWidgets('LeaderboardScreen handles unconfigured Firebase gracefully', (
    WidgetTester tester,
  ) async {
    LeaderboardService.instance.isFirebaseReady = false;
    LeaderboardService.instance.recordSessionBest(14);

    await tester.pumpWidget(
      const MaterialApp(
        home: LeaderboardScreen(currentPlayerName: 'Ash'),
      ),
    );

    expect(find.text('LIVE LEADERBOARD'), findsOneWidget);
    expect(find.text('Firebase Not Configured Yet'), findsOneWidget);
    expect(find.text('Session Best: 14'), findsOneWidget);
  });

  testWidgets('PsyduckSprite renders in normal and game-over states', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              PsyduckSprite(velocity: -200, isGameOver: false, size: 64),
              PsyduckSprite(velocity: 300, isGameOver: true, size: 64),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(PsyduckSprite), findsNWidgets(2));
  });
}
