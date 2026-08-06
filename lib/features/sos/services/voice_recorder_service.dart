import 'dart:io';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';

/// Records audio automatically when an SOS is triggered and saves it to the
/// device. Recordings stay local only — nothing is uploaded to the cloud,
/// so there's no storage cost and no dependency on internet connectivity
/// for the recording itself.
class VoiceRecorderService {
  final AudioRecorder _recorder = AudioRecorder();

  /// How long to record for each SOS trigger.
  static const Duration recordingDuration = Duration(minutes: 2);

  /// Filename prefix used to identify SOS recordings among other files in
  /// the documents directory.
  static const String _filePrefix = 'sos_audio_';

  /// Starts recording immediately and returns the local file path once
  /// recording has started (not once it's finished). Recording auto-stops
  /// after [recordingDuration].
  Future<String?> startRecording() async {
    final hasPermission = await _recorder.hasPermission();
    if (!hasPermission) return null;

    final dir = await getApplicationDocumentsDirectory();
    final fileName =
        '$_filePrefix${DateTime.now().millisecondsSinceEpoch}.m4a';
    final path = '${dir.path}/$fileName';

    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: path,
    );

    // Auto-stop after the configured duration so it never records forever
    // in the background.
    Future.delayed(recordingDuration, () async {
      if (await _recorder.isRecording()) {
        await _recorder.stop();
      }
    });

    return path;
  }

  /// Stops recording now (if still active) and returns the local file path.
  Future<String?> stopRecording() async {
    if (await _recorder.isRecording()) {
      return await _recorder.stop();
    }
    return null;
  }

  /// Lists all saved SOS recordings, most recent first. Each entry includes
  /// the file path and the timestamp parsed from its filename.
  Future<List<SosRecording>> listRecordings() async {
    final dir = await getApplicationDocumentsDirectory();
    if (!await dir.exists()) return [];

    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.split('/').last.startsWith(_filePrefix))
        .toList();

    final recordings = <SosRecording>[];
    for (final file in files) {
      final fileName = file.path.split('/').last;
      final millisStr = fileName
          .replaceFirst(_filePrefix, '')
          .replaceFirst('.m4a', '');
      final millis = int.tryParse(millisStr);
      final timestamp = millis != null
          ? DateTime.fromMillisecondsSinceEpoch(millis)
          : await file.lastModified();
      final sizeBytes = await file.length();

      recordings.add(SosRecording(
        path: file.path,
        timestamp: timestamp,
        sizeBytes: sizeBytes,
      ));
    }

    recordings.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return recordings;
  }

  /// Deletes a single recording from disk.
  Future<void> deleteRecording(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }

  /// Deletes all saved SOS recordings.
  Future<void> deleteAllRecordings() async {
    final recordings = await listRecordings();
    for (final r in recordings) {
      await deleteRecording(r.path);
    }
  }

  Future<void> dispose() async {
    if (await _recorder.isRecording()) {
      await _recorder.stop();
    }
    _recorder.dispose();
  }
}

/// A single saved SOS voice recording on-device.
class SosRecording {
  final String path;
  final DateTime timestamp;
  final int sizeBytes;

  SosRecording({
    required this.path,
    required this.timestamp,
    required this.sizeBytes,
  });

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    return '${(sizeBytes / 1024).toStringAsFixed(0)} KB';
  }
}