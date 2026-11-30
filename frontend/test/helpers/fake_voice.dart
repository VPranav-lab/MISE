import 'package:mise/features/cooking/voice_service.dart';

/// Records what the app says and lets tests "speak" phrases.
class FakeVoiceService implements VoiceService {
  FakeVoiceService({this.available = true});

  /// False simulates a refused microphone.
  bool available;
  bool listening = false;
  bool disposed = false;
  final spoken = <String>[];
  void Function(String)? _onPhrase;

  /// Simulates the user saying [phrase].
  void hear(String phrase) => _onPhrase?.call(phrase);

  @override
  Future<bool> startListening({
    required void Function(String phrase) onPhrase,
    required void Function(String message) onError,
  }) async {
    if (!available) return false;
    _onPhrase = onPhrase;
    listening = true;
    return true;
  }

  @override
  Future<void> stopListening() async => listening = false;

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  Future<void> dispose() async => disposed = true;
}
