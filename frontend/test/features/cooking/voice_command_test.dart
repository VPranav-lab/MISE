import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/cooking/voice_command.dart';

void main() {
  test('the three D1 commands', () {
    expect(parseVoiceCommand('next step'), VoiceCommand.next);
    expect(parseVoiceCommand('repeat'), VoiceCommand.repeat);
    expect(parseVoiceCommand('back'), VoiceCommand.back);
  });

  test('natural variations', () {
    expect(parseVoiceCommand('Next.'), VoiceCommand.next);
    expect(parseVoiceCommand("OK I'm done"), VoiceCommand.next);
    expect(parseVoiceCommand('can you say that again'), VoiceCommand.repeat);
    expect(parseVoiceCommand('go to the previous step'), VoiceCommand.back);
    expect(parseVoiceCommand('go back to the next one'), VoiceCommand.back);
  });

  test('anything else is ignored', () {
    expect(parseVoiceCommand(''), isNull);
    expect(parseVoiceCommand('the eggs are ready'), isNull);
  });
}
