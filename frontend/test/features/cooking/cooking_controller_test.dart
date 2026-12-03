import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/cooking/cooking_controller.dart';
import 'package:mise/features/recipes/data/recipe_repository.dart';

import '../../helpers/fake_voice.dart';

void main() {
  late FakeVoiceService voice;
  late CookingController cooking;

  setUp(() {
    voice = FakeVoiceService();
    cooking = CookingController(recipe: demoRecipes.first, voice: voice);
  });

  test('steps 1 to 5 with 20/40/60/80/100% progress', () {
    expect(cooking.stepIndex, 0);
    expect(cooking.progress, closeTo(0.2, 1e-9));
    for (var i = 0; i < 4; i++) {
      cooking.next();
    }
    expect(cooking.isLast, isTrue);
    expect(cooking.progress, 1);
    cooking.next(); // already last: stays
    expect(cooking.stepIndex, 4);
    cooking.back();
    expect(cooking.stepIndex, 3);
  });

  test('back on the first step stays on it', () {
    cooking.back();
    expect(cooking.stepIndex, 0);
    expect(cooking.voiceMessage, 'This is the first step.');
  });

  test('repeat reads the current step aloud, even in manual mode', () {
    cooking.repeat();
    expect(voice.spoken.single, startsWith('Step 1. Beat the eggs.'));
  });

  test('switching to voice keeps the step and reads it', () async {
    cooking.next();
    await cooking.setMode(CookingMode.voice);

    expect(cooking.mode, CookingMode.voice);
    expect(cooking.stepIndex, 1);
    expect(voice.listening, isTrue);
    expect(voice.spoken.last, startsWith('Step 2. Add spinach and salt.'));

    await cooking.setMode(CookingMode.manual);
    expect(cooking.stepIndex, 1);
    expect(voice.listening, isFalse);
  });

  test('voice commands drive the steps', () async {
    await cooking.setMode(CookingMode.voice);
    voice.hear('next step');
    voice.hear('next');
    expect(cooking.stepIndex, 2);
    voice.hear('go back');
    expect(cooking.stepIndex, 1);
    voice.hear('repeat please');
    expect(voice.spoken.last, startsWith('Step 2.'));
    voice.hear('hello');
    expect(cooking.stepIndex, 1);
    expect(cooking.voiceMessage, contains('Say "next step"'));
    expect(cooking.lastHeard, 'hello');
  });

  test(
    'a refused microphone falls back to manual with an explanation',
    () async {
      voice.available = false;
      await cooking.setMode(CookingMode.voice);
      expect(cooking.mode, CookingMode.manual);
      expect(cooking.voiceMessage, contains('microphone'));
    },
  );

  test('dispose releases the voice service', () {
    cooking.dispose();
    expect(voice.disposed, isTrue);
  });
}
