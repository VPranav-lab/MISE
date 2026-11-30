import 'package:material_ui/material_ui.dart';

import '../recipes/models/recipe.dart';
import 'voice_command.dart';
import 'voice_service.dart';

enum CookingMode { manual, voice }

/// State of Cooking Mode (UI-05): current step, progress, Manual / Voice.
///
/// Switching mode keeps the current step (handover p. 10). Voice mode
/// reads each step aloud and obeys "next step", "repeat" and "back"; if
/// the microphone is unavailable it falls back to manual with a message.
class CookingController extends ChangeNotifier {
  // Callers write `voice:`; the field stays private.
  CookingController({required this.recipe, required this._voice});

  final Recipe recipe;
  final VoiceService _voice;

  int _index = 0;
  CookingMode _mode = CookingMode.manual;
  bool _startingVoice = false;
  String? _voiceMessage;
  String? _lastHeard;
  bool _disposed = false;

  int get stepIndex => _index;
  int get stepCount => recipe.steps.length;
  RecipeStep get step => recipe.steps[_index];
  bool get isFirst => _index == 0;
  bool get isLast => _index == stepCount - 1;

  /// 0.2, 0.4 … 1.0 for five steps.
  double get progress => (_index + 1) / stepCount;
  CookingMode get mode => _mode;
  bool get startingVoice => _startingVoice;

  /// Feedback shown in the Voice status card.
  String? get voiceMessage => _voiceMessage;
  String? get lastHeard => _lastHeard;

  void next() {
    if (isLast) {
      _say('This is the last step. Tap Finish Cooking when you are done.');
      return;
    }
    _index++;
    _voiceMessage = 'Step ${_index + 1} of $stepCount';
    _announceStep();
  }

  void back() {
    if (isFirst) {
      _say('This is the first step.');
      return;
    }
    _index--;
    _voiceMessage = 'Back to step ${_index + 1} of $stepCount';
    _announceStep();
  }

  /// Reads the current instruction again, in both modes.
  void repeat() {
    _voiceMessage = 'Repeating step ${_index + 1}';
    notifyListeners();
    _voice.speak(_spokenStep());
  }

  Future<void> setMode(CookingMode mode) async {
    if (mode == _mode || _startingVoice) return;
    if (mode == CookingMode.manual) {
      _mode = CookingMode.manual;
      _voiceMessage = null;
      notifyListeners();
      await _voice.stopListening();
      return;
    }

    _startingVoice = true;
    _voiceMessage = null;
    notifyListeners();
    final ok = await _voice.startListening(
      onPhrase: onPhrase,
      onError: _fallBackToManual,
    );
    if (_disposed) return;
    _startingVoice = false;
    if (!ok) {
      _fallBackToManual(
        'Voice control is not available. Allow the microphone in the '
        'phone settings, or use the buttons.',
      );
      return;
    }
    _mode = CookingMode.voice;
    _voiceMessage = 'Listening…';
    notifyListeners();
    await _voice.speak(_spokenStep());
  }

  /// Called with each phrase heard in Voice mode.
  void onPhrase(String phrase) {
    _lastHeard = phrase;
    switch (parseVoiceCommand(phrase)) {
      case VoiceCommand.next:
        next();
      case VoiceCommand.back:
        back();
      case VoiceCommand.repeat:
        repeat();
      case null:
        _voiceMessage = 'Say "next step", "repeat" or "back".';
        notifyListeners();
    }
  }

  void _announceStep() {
    notifyListeners();
    if (_mode == CookingMode.voice) _voice.speak(_spokenStep());
  }

  void _say(String message) {
    _voiceMessage = message;
    notifyListeners();
    if (_mode == CookingMode.voice) _voice.speak(message);
  }

  void _fallBackToManual(String message) {
    if (_disposed) return;
    _mode = CookingMode.manual;
    _startingVoice = false;
    _voiceMessage = message;
    notifyListeners();
  }

  String _spokenStep() =>
      'Step ${_index + 1}. ${step.title}. ${step.instruction}';

  @override
  void dispose() {
    _disposed = true;
    _voice.dispose();
    super.dispose();
  }
}
