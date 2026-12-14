import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';


class SoundService {
  SoundService._();

  static final SoundService instance = SoundService._();

  static const String _flapAsset = 'sounds/psyduck_flap.mp3';
  static const String _scoreAsset = 'sounds/score_point.mp3';
  static const String _crashAsset = 'sounds/psyduck_crash.mp3';

  /// Reactive mute state shared across EntryScreen and GameScreen.
  final ValueNotifier<bool> isMutedNotifier = ValueNotifier<bool>(false);

  bool get isMuted => isMutedNotifier.value;

  set isMuted(bool value) {
    isMutedNotifier.value = value;
  }

  void toggleMute() {
    isMutedNotifier.value = !isMutedNotifier.value;
  }

  // Round-robin pool of low-latency players so rapid flap taps never cut off.
  final List<AudioPlayer> _flapPool = <AudioPlayer>[];
  int _flapPoolIndex = 0;
  AudioPlayer? _scorePlayer;
  AudioPlayer? _crashPlayer;

  // Cache asset availability checks so missing .mp3 files never spam errors.
  final Map<String, bool> _assetAvailable = <String, bool>{};

  Future<bool> _hasAsset(String relativeAssetPath) async {
    final cached = _assetAvailable[relativeAssetPath];
    if (cached != null) {
      return cached;
    }
    try {
      await rootBundle.load('assets/$relativeAssetPath');
      _assetAvailable[relativeAssetPath] = true;
      return true;
    } catch (_) {
      _assetAvailable[relativeAssetPath] = false;
      return false;
    }
  }

  Future<AudioPlayer> _createLowLatencyPlayer() async {
    final player = AudioPlayer();
    await player.setPlayerMode(PlayerMode.lowLatency);
    await player.setReleaseMode(ReleaseMode.stop);
    return player;
  }

  Future<void> _playAsset(
    String relativeAssetPath, {
    required bool useFlapPool,
    bool isCrash = false,
  }) async {
    if (isMuted) {
      return;
    }

    try {
      final exists = await _hasAsset(relativeAssetPath);
      if (!exists) {
        return;
      }

      AudioPlayer player;
      if (useFlapPool) {
        if (_flapPool.length < 3) {
          player = await _createLowLatencyPlayer();
          _flapPool.add(player);
        } else {
          player = _flapPool[_flapPoolIndex % _flapPool.length];
          _flapPoolIndex = (_flapPoolIndex + 1) % _flapPool.length;
        }
      } else if (isCrash) {
        _crashPlayer ??= await _createLowLatencyPlayer();
        player = _crashPlayer!;
      } else {
        _scorePlayer ??= await _createLowLatencyPlayer();
        player = _scorePlayer!;
      }

      await player.stop();
      await player.play(
        AssetSource(relativeAssetPath),
        mode: PlayerMode.lowLatency,
      );
    } catch (e) {
      debugPrint('SoundService skipped "$relativeAssetPath": $e');
    }
  }

  /// Plays Psyduck's "Psy!" quack on every jump tap.
  Future<void> playFlap() => _playAsset(_flapAsset, useFlapPool: true);

  /// Plays the point chime when passing a pillar or collecting a +3 orb.
  Future<void> playScore() => _playAsset(_scoreAsset, useFlapPool: false);

  /// Plays Psyduck's "Psy-ay-ay!" dizzy crash sound on collision.
  Future<void> playCrash() =>
      _playAsset(_crashAsset, useFlapPool: false, isCrash: true);

  Future<void> dispose() async {
    try {
      for (final player in _flapPool) {
        await player.dispose();
      }
      _flapPool.clear();
      await _scorePlayer?.dispose();
      _scorePlayer = null;
      await _crashPlayer?.dispose();
      _crashPlayer = null;
    } catch (e) {
      debugPrint('SoundService dispose ignored error: $e');
    }
  }
}
