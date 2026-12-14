import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Handles Firebase Cloud Firestore leaderboard reads/writes and session bests.
class LeaderboardService {
  LeaderboardService._();

  static final LeaderboardService instance = LeaderboardService._();

  static const String collectionName = 'leaderboard';

  /// Set during app startup in `main()` after `Firebase.initializeApp()`.
  bool isFirebaseReady = false;

  /// Personal best score for the current app session.
  int sessionBestScore = 0;

  /// Updates the session personal best and returns true if a new record was set.
  bool recordSessionBest(int score) {
    if (score > sessionBestScore) {
      sessionBestScore = score;
      return true;
    }
    return false;
  }

  /// Live stream of the top 25 scores sorted descending.
  Stream<QuerySnapshot<Map<String, dynamic>>> topScoresStream() {
    return FirebaseFirestore.instance
        .collection(collectionName)
        .orderBy('score', descending: true)
        .limit(25)
        .snapshots();
  }

  /// Saves a player's run score to Firestore (`leaderboard` collection).
  ///
  /// Returns `true` if submitted cleanly, `false` if Firebase is unavailable
  /// or the submission fails.
  Future<bool> submitScore({
    required String name,
    required int score,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty || !isFirebaseReady) {
      return false;
    }

    try {
      await FirebaseFirestore.instance
          .collection(collectionName)
          .add(<String, dynamic>{
            'name': trimmedName,
            'score': score,
            'createdAt': FieldValue.serverTimestamp(),
          })
          .timeout(const Duration(seconds: 6));
      return true;
    } catch (e) {
      debugPrint('LeaderboardService submitScore error: $e');
      return false;
    }
  }
}
