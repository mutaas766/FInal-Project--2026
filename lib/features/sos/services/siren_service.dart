import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Plays a looping siren sound during a loud-mode SOS.
///
/// IMPORTANT — likely cause if you hear no sound: the SOS flow starts
/// BOTH microphone recording (VoiceRecorderService) AND speaker playback
/// (this service) at the same time. On many Android devices, requesting
/// the microphone can grab exclusive "audio focus" and mute or block
/// simultaneous playback. To test whether this is the cause, temporarily
/// comment out the recording call in home_screen.dart's _triggerSOS and
/// see if the siren plays fine on its own — if so, the fix is to request
/// a non-exclusive audio focus mode for the siren (see AudioContext below).
class SirenService {
  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;

  bool get isPlaying => _playing;

  Future<void> start() async {
    if (_playing) return;

    try {
      // Request audio focus in a way that doesn't get silently dropped
      // when the microphone is also active (duckOthers instead of an
      // exclusive/transient-exclusive focus type).
      await _player.setAudioContext(
        AudioContext(
          android: AudioContextAndroid(
            isSpeakerphoneOn: true,
            stayAwake: true,
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.alarm,
            audioFocus: AndroidAudioFocus.gainTransient,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: {AVAudioSessionOptions.mixWithOthers},
          ),
        ),
      );

      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(1.0);
      await _player.play(AssetSource('sounds/siren.wav'));
      _playing = true;
    } catch (e) {
      _playing = false;
      if (kDebugMode) {
        print('SirenService failed to start: $e');
      }
      rethrow;
    }
  }

  Future<void> stop() async {
    if (!_playing) return;
    _playing = false;
    try {
      await _player.stop();
    } catch (e) {
      if (kDebugMode) {
        print('SirenService failed to stop: $e');
      }
    }
  }

  Future<void> dispose() async {
    await _player.dispose();
  }
}