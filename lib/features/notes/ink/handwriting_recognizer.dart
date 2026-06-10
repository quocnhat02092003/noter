import 'package:flutter/foundation.dart';
import 'package:google_mlkit_digital_ink_recognition/google_mlkit_digital_ink_recognition.dart'
    as mlkit;

import 'ink_models.dart';

/// Outcome of a handwriting recognition attempt.
class HandwritingResult {
  const HandwritingResult._({
    required this.supported,
    this.text,
    this.error,
  });

  const HandwritingResult.success(String? text)
      : this._(supported: true, text: text);
  const HandwritingResult.unsupported()
      : this._(supported: false);
  const HandwritingResult.failure(String error)
      : this._(supported: true, error: error);

  final bool supported;
  final String? text;
  final String? error;

  bool get isSuccess => supported && error == null;
}

/// On-device handwriting → text via Google ML Kit Digital Ink.
///
/// Only runs on Android/iOS (the plugin is native); elsewhere it reports
/// [HandwritingResult.unsupported] so the rest of the app keeps working. The
/// language model is downloaded on first use.
class HandwritingRecognizer {
  /// Tries [languageCode] first, then falls back through [fallbacks] (handy
  /// because ML Kit may not ship a Vietnamese model on every platform).
  Future<HandwritingResult> recognize(
    List<Stroke> strokes, {
    String languageCode = 'vi',
    List<String> fallbacks = const ['en'],
  }) async {
    final isMobile = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    if (!isMobile) return const HandwritingResult.unsupported();
    if (strokes.isEmpty) return const HandwritingResult.success('');

    final ink = _toInk(strokes);
    for (final code in [languageCode, ...fallbacks]) {
      final result = await _recognizeWith(code, ink);
      if (result.isSuccess) return result;
    }
    return const HandwritingResult.failure('Không nhận diện được chữ viết tay');
  }

  Future<HandwritingResult> _recognizeWith(String code, mlkit.Ink ink) async {
    final manager = mlkit.DigitalInkRecognizerModelManager();
    mlkit.DigitalInkRecognizer? recognizer;
    try {
      final downloaded = await manager.isModelDownloaded(code);
      if (!downloaded) {
        await manager.downloadModel(code);
      }
      recognizer = mlkit.DigitalInkRecognizer(languageCode: code);
      final candidates = await recognizer.recognize(ink);
      final text = candidates.isEmpty ? '' : candidates.first.text;
      return HandwritingResult.success(text);
    } catch (e) {
      return HandwritingResult.failure(e.toString());
    } finally {
      await recognizer?.close();
    }
  }

  mlkit.Ink _toInk(List<Stroke> strokes) {
    final ink = mlkit.Ink();
    var t = 0;
    for (final s in strokes) {
      final mlStroke = mlkit.Stroke();
      for (final p in s.points) {
        mlStroke.points.add(mlkit.StrokePoint(x: p.x, y: p.y, t: t));
        t += 16; // synthetic ~60fps timestamps (we don't capture real time)
      }
      ink.strokes.add(mlStroke);
    }
    return ink;
  }
}
