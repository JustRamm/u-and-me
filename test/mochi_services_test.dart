import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:u_and_me/services/daily_quest_service.dart';
import 'package:u_and_me/services/mochi_prompt_service.dart';
import 'package:u_and_me/services/sound_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MochiPromptService Tests', () {
    setUpAll(() async {
      await MochiPromptService.instance.ensureLoaded();
    });

    test('loads config, failover models, and role ontology', () {
      final config = MochiPromptService.instance.config;
      expect(config.model, isNotEmpty);
      expect(config.failoverModels, contains('gemini-2.5-flash'));
      expect(config.failoverModels, contains('gemini-2.0-flash'));

      final engHint = MochiPromptService.instance.buildRoleKnowledgeHint('Software Engineer');
      expect(engHint, contains('Role Ontology Profile'));

      final promptText = MochiPromptService.instance.buildSystemInstruction(
        isClockedIn: false,
        isOnBreak: false,
        clockInTime: '',
      );
      expect(promptText, contains('Cyber Alien'));
      expect(promptText, contains('Mind Empowered'));
      expect(promptText, contains('Abiram'));
    });

    test('detectCognitiveDistortions identifies workplace cognitive patterns', () {
      final distortions = MochiPromptService.instance.detectCognitiveDistortions(
        'I will get fired, everyone hates me, I always mess up and I should be perfect.',
      );
      expect(distortions, contains('Catastrophizing'));
      expect(distortions, contains('All-or-Nothing / Overgeneralization'));
      expect(distortions, contains('Mind Reading'));
    });

    test('ensureCompleteSentence guarantees valid sentence termination', () {
      expect(
        MochiPromptService.instance.ensureCompleteSentence('Hey bestie, take a breath!'),
        'Hey bestie, take a breath!',
      );
      expect(
        MochiPromptService.instance.ensureCompleteSentence('You got this. Keep going and'),
        'You got this.',
      );
      expect(
        MochiPromptService.instance.ensureCompleteSentence('Take care'),
        'Take care.',
      );
    });

    test('MochiIntentAnalysis.fallback returns safe non-blocking default', () {
      final intent = MochiIntentAnalysis.fallback('hi mochi');
      expect(intent.isOffTopic, isFalse);
      expect(intent.primaryIntent, 'general_support');
      expect(intent.emotionalState, 'calm');
    });
  });

  group('DailyQuestService 365-Day & Nudge Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('generates valid quests across all 365 days of the year', () {
      for (int day = 0; day < 365; day++) {
        final quest = DailyQuestService.instance.getQuestForDayOffset(day);
        expect(quest['title'], isNotNull);
        expect(quest['title']!.trim(), isNotEmpty);
        expect(quest['description'], isNotNull);
        expect(quest['description']!.trim(), isNotEmpty);
        expect(quest['reward'], isNotNull);
        expect(quest['reward']!.trim(), isNotEmpty);
      }
    });

    test('persists completion and suppresses duplicate same-day Mochi nudge', () async {
      final quest = await DailyQuestService.instance.getTodayQuest();
      expect(quest['title'], isNotEmpty);
      expect(await DailyQuestService.instance.isTodayQuestCompleted(), isFalse);

      final firstNudge = await DailyQuestService.instance.consumeIncompleteQuestForMochiNudge();
      expect(firstNudge, isNotNull);

      final secondNudgeSameDay =
          await DailyQuestService.instance.consumeIncompleteQuestForMochiNudge();
      expect(secondNudgeSameDay, isNull);

      await DailyQuestService.instance.completeTodayQuest();
      expect(await DailyQuestService.instance.isTodayQuestCompleted(), isTrue);
    });
  });

  group('SoundService Central Audio-Focus Coordinator Tests', () {
    test('handles rapid call-active state transitions without throwing', () async {
      for (int i = 0; i < 50; i++) {
        await SoundService.setCallActive(true);
        await SoundService.playMessageOpenSound();
        await SoundService.setCallActive(false);
      }
    });
  });
}
