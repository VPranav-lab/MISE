/// Commands understood in Voice mode (D1 FR6).
enum VoiceCommand { next, back, repeat }

/// Turns what the user said into a command, or null if it is not one.
///
/// Tolerant on purpose: speech recognition rarely returns exactly
/// "next step", so it looks for key words anywhere in the phrase.
/// "back" wins over "next" ("go back to the previous step").
VoiceCommand? parseVoiceCommand(String spoken) {
  final words = spoken
      .toLowerCase()
      .split(RegExp(r'[^a-z]+'))
      .where((w) => w.isNotEmpty)
      .toSet();
  if (words.isEmpty) return null;

  if (words.intersection({'back', 'previous', 'before'}).isNotEmpty) {
    return VoiceCommand.back;
  }
  if (words.intersection({'repeat', 'again', 'pardon'}).isNotEmpty) {
    return VoiceCommand.repeat;
  }
  if (words.intersection({'next', 'continue', 'done', 'forward'}).isNotEmpty) {
    return VoiceCommand.next;
  }
  return null;
}
