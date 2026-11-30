import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Hands-free cooking (D1 FR6): listens for spoken phrases and reads text
/// aloud. Screens use this interface so tests can replace the microphone.
abstract interface class VoiceService {
  /// Starts listening continuously. Returns false when speech recognition
  /// is unavailable or the microphone permission is refused.
  Future<bool> startListening({
    required void Function(String phrase) onPhrase,
    required void Function(String message) onError,
  });

  Future<void> stopListening();

  /// Reads [text] aloud. Listening pauses meanwhile, so the app does not
  /// hear itself, and resumes afterwards if it was active.
  Future<void> speak(String text);

  Future<void> dispose();
}

/// Implementation on the phone's speech recognizer and text-to-speech.
class DeviceVoiceService implements VoiceService {
  DeviceVoiceService({SpeechToText? speech, FlutterTts? tts})
    : _speech = speech ?? SpeechToText(),
      _tts = tts ?? FlutterTts();

  final SpeechToText _speech;
  final FlutterTts _tts;

  bool _active = false;
  bool _speaking = false;
  void Function(String)? _onPhrase;
  void Function(String)? _onError;

  @override
  Future<bool> startListening({
    required void Function(String phrase) onPhrase,
    required void Function(String message) onError,
  }) async {
    _onPhrase = onPhrase;
    _onError = onError;
    // Also asks for the microphone permission the first time.
    final available = await _speech.initialize(
      onStatus: _onStatus,
      onError: _onSpeechError,
    );
    if (!available) return false;
    _active = true;
    await _listen();
    return true;
  }

  Future<void> _listen() async {
    if (!_active || _speaking || _speech.isListening) return;
    await _speech.listen(
      onResult: (result) {
        if (result.finalResult && result.recognizedWords.isNotEmpty) {
          _onPhrase?.call(result.recognizedWords);
        }
      },
      listenOptions: SpeechListenOptions(
        partialResults: false,
        listenFor: const Duration(minutes: 1),
        pauseFor: const Duration(seconds: 4),
      ),
    );
  }

  /// Android stops listening after a silence; restart while active.
  void _onStatus(String status) {
    if (status == SpeechToText.doneStatus ||
        status == SpeechToText.notListeningStatus) {
      Future<void>.delayed(const Duration(milliseconds: 300), _listen);
    }
  }

  void _onSpeechError(SpeechRecognitionError error) {
    // "No match" and timeouts are normal silences, not real errors.
    if (error.permanent && !error.errorMsg.contains('no_match')) {
      _onError?.call('Voice control stopped (${error.errorMsg}).');
    }
  }

  @override
  Future<void> stopListening() async {
    _active = false;
    await _speech.stop();
  }

  @override
  Future<void> speak(String text) async {
    _speaking = true;
    await _speech.stop();
    try {
      await _tts.awaitSpeakCompletion(true);
      await _tts.speak(text);
    } finally {
      _speaking = false;
      unawaited(_listen());
    }
  }

  @override
  Future<void> dispose() async {
    _active = false;
    await _speech.cancel();
    await _tts.stop();
  }
}
