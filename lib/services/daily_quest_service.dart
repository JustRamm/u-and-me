import 'package:shared_preferences/shared_preferences.dart';

/// Manages the 365-day Daily Joy Quest rotation, completion persistence,
/// and proactive Mochi nudges when a quest is left incomplete.
class DailyQuestService {
  DailyQuestService._();
  static final DailyQuestService instance = DailyQuestService._();

  static const String _keyLastDate = 'daily_quest_last_date';
  static const String _keyLastTitle = 'daily_quest_last_title';
  static const String _keyCompletedDate = 'daily_quest_completed_date';
  static const String _keyIncompleteQuest = 'daily_quest_incomplete_title';
  static const String _keyNudgedDate = 'mochi_proactive_quest_nudged_date';
  static const String _keyGreetingDate = 'mochi_proactive_greeting_date';
  static const String _keyRewardWeights = 'daily_quest_reward_weights';

  static String _todayKey([DateTime? dt]) {
    final now = dt ?? DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static int _dayOfYear([DateTime? dt]) {
    final now = dt ?? DateTime.now();
    final start = DateTime(now.year, 1, 1);
    return now.difference(start).inDays; // 0..365
  }

  static const List<Map<String, String>> _baseQuests = [
    {
      'title': 'Thank a teammate for their help this week',
      'description': 'Send an appreciation note or shoutout to a colleague who supported you.',
      'reward': '+1 NGL Note',
    },
    {
      'title': 'Take a 5-minute hydration and stretch break',
      'description': 'Step away from your desk, stretch your shoulders, and drink a glass of water.',
      'reward': '+5% Energy',
    },
    {
      'title': 'Share a win in the NGL Jar',
      'description': 'Drop a positive workplace accomplishment into the team appreciation jar.',
      'reward': '+1 NGL Note',
    },
    {
      'title': 'Invite a colleague for a 10-minute coffee sync',
      'description': 'Connect with a teammate for a casual, non-work catch-up to foster team warmth.',
      'reward': '+5% Team Bond',
    },
    {
      'title': 'Do a 60-second breathing reset',
      'description': 'Pause, take 4 slow deep breaths, and clear your mind before your next meeting.',
      'reward': '+5% Wellness',
    },
    {
      'title': 'Set a 25-minute focus sprint',
      'description': 'Block 25 minutes with notifications muted to complete one key priority task.',
      'reward': '+10% Focus',
    },
    {
      'title': 'Do a 3-minute neck & shoulder desk stretch',
      'description': 'Relieve physical tension built up from heavy work sessions.',
      'reward': '+5% Reset',
    },
    {
      'title': 'Log 2 recent achievements from this week',
      'description': 'Recognize your own impact and build confidence in your professional role.',
      'reward': '+5% Self Confidence',
    },
    {
      'title': 'Clear 5 old items from your inbox or to-do list',
      'description': 'Declutter your digital workspace to reduce background mental load.',
      'reward': '+5% Clarity',
    },
    {
      'title': 'Write down 1 thing you are grateful for today',
      'description': 'Take 30 seconds to note a small moment or person that made today better.',
      'reward': '+5% Joy',
    },
    {
      'title': 'Take a screen-free lunch or snack break',
      'description': 'Step away from Slack, email, and feeds for 15 minutes while you eat.',
      'reward': '+10% Recharge',
    },
    {
      'title': 'Give specific praise on a teammate’s work',
      'description': 'Tell someone exactly what they did well today—details make praise stick.',
      'reward': '+1 NGL Note',
    },
    {
      'title': 'Look out a window for 2 minutes (20-20-20 rule)',
      'description': 'Rest your eyes by focusing on something 20+ feet away.',
      'reward': '+5% Eye Relief',
    },
    {
      'title': 'Wrap up your top 1 priority before checking messages',
      'description': 'Protect your first 30 minutes of energy for meaningful work.',
      'reward': '+10% Focus',
    },
    {
      'title': 'Check in on a quiet teammate',
      'description': 'Send a friendly message asking how their week is going.',
      'reward': '+5% Team Bond',
    },
    {
      'title': 'Declutter your physical desk space',
      'description': 'Spend 3 minutes tidying cables, cups, and papers around your workspace.',
      'reward': '+5% Calm',
    },
    {
      'title': 'Listen to one calming track between tasks',
      'description': 'Put on headphones for 3 minutes to reset your nervous system.',
      'reward': '+5% Wellness',
    },
    {
      'title': 'Set a firm sign-off time for today',
      'description': 'Decide when work ends today and honor that boundary.',
      'reward': '+10% Balance',
    },
    {
      'title': 'Ask for feedback on one small thing you’re working on',
      'description': 'Early input saves hours of rework and builds trust.',
      'reward': '+5% Growth Focus',
    },
    {
      'title': 'Take a 5-minute walk without your phone',
      'description': 'Move your legs and let your mind wander without notifications.',
      'reward': '+10% Energy',
    },
    {
      'title': 'Celebrate a small mistake you learned from',
      'description': 'Reframe one hiccup this week as a lesson instead of self-criticism.',
      'reward': '+5% Resilience',
    },
    {
      'title': 'Drink a full glass of water right now',
      'description': 'Hydration directly boosts focus and afternoon mood.',
      'reward': '+5% Energy',
    },
    {
      'title': 'Share a helpful resource or tip with your team',
      'description': 'Post a shortcut, article, or trick that saved you time recently.',
      'reward': '+5% Team Bond',
    },
    {
      'title': 'Do a 60-second posture & jaw-unclench check',
      'description': 'Drop your shoulders, unclench your jaw, and sit tall.',
      'reward': '+5% Reset',
    },
  ];

  static const List<String> _seasonalThemes = [
    'Fresh Start',
    'Steady Focus',
    'Kindness',
    'Mindful Pace',
    'Team Warmth',
    'Deep Breath',
    'Clarity',
    'Gratitude',
    'Resilience',
    'Balance',
    'Reflection',
    'Momentum',
  ];

  static const List<String> _timePrompts = [
    'today',
    'this morning',
    'before wrapping up',
    'during your midday reset',
    'when you take a breather',
    'as your mini win',
    'for a calmer shift',
    'for your wellbeing',
    'to recharge your battery',
    'to keep your streak going',
    'with zero pressure',
    'at your own pace',
    'for a brighter afternoon',
    'to boost your mood',
    'as a quick self-check',
    'to stay grounded',
  ];

  /// Returns a unique quest for every day of the 365-day year (index 0..365).
  Map<String, String> getQuestForDayOffset(int dayOffset) {
    final normalizedDay = ((dayOffset % 366) + 366) % 366;
    final base = _baseQuests[normalizedDay % _baseQuests.length];
    final cycle = normalizedDay ~/ _baseQuests.length; // 0..15
    final theme = _seasonalThemes[(normalizedDay ~/ 30) % _seasonalThemes.length];
    final prompt = _timePrompts[cycle % _timePrompts.length];

    final dayNumber = normalizedDay + 1;
    final baseTitle = base['title']!;
    final title = cycle == 0 ? baseTitle : '$baseTitle ($prompt)';

    return {
      'title': title,
      'description': '${base['description']} • Day $dayNumber ($theme)',
      'reward': base['reward']!,
      'dayNumber': '$dayNumber',
    };
  }

  /// Loads today's quest and checks if the previous active day's quest was left incomplete.
  Future<Map<String, String>> getTodayQuest() async {
    final prefs = await SharedPreferences.getInstance();
    final today = _todayKey();
    final lastDate = prefs.getString(_keyLastDate);
    final completedDate = prefs.getString(_keyCompletedDate);
    final lastTitle = prefs.getString(_keyLastTitle);

    final quest = await _pickWeightedQuestForDay(_dayOfYear(), prefs);

    if (lastDate != null &&
        lastDate != today &&
        lastTitle != null &&
        lastTitle.isNotEmpty &&
        completedDate != lastDate) {
      await prefs.setString(_keyIncompleteQuest, lastTitle);
    }

    await prefs.setString(_keyLastDate, today);
    await prefs.setString(_keyLastTitle, quest['title']!);
    return quest;
  }

  Future<bool> isTodayQuestCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyCompletedDate) == _todayKey();
  }

  Future<Map<String, String>> _pickWeightedQuestForDay(
    int dayOffset,
    SharedPreferences prefs,
  ) async {
    final weightsRaw = prefs.getStringList(_keyRewardWeights) ?? const [];
    if (weightsRaw.isEmpty) {
      return getQuestForDayOffset(dayOffset);
    }
    final Map<String, int> counts = {};
    for (final entry in weightsRaw) {
      final parts = entry.split(':');
      if (parts.length == 2) {
        counts[parts[0]] = int.tryParse(parts[1]) ?? 0;
      }
    }
    // Score 3 candidate quests around today's offset and pick the one matching user's preferred reward category
    Map<String, String> best = getQuestForDayOffset(dayOffset);
    int bestScore = counts[best['reward']] ?? 0;
    for (final delta in [1, 7]) {
      final cand = getQuestForDayOffset(dayOffset + delta);
      final score = counts[cand['reward']] ?? 0;
      if (score > bestScore) {
        best = cand;
        bestScore = score;
      }
    }
    return best;
  }

  Future<void> completeTodayQuest() async {
    final prefs = await SharedPreferences.getInstance();
    final today = _todayKey();
    await prefs.setString(_keyCompletedDate, today);
    await prefs.remove(_keyIncompleteQuest);

    final currentTitle = prefs.getString(_keyLastTitle) ?? '';
    final matched = _baseQuests.firstWhere(
      (q) => currentTitle.startsWith(q['title'] ?? ''),
      orElse: () => _baseQuests.first,
    );
    final reward = matched['reward'] ?? '+5% Wellness';
    final weightsRaw = prefs.getStringList(_keyRewardWeights) ?? [];
    final Map<String, int> counts = {};
    for (final entry in weightsRaw) {
      final parts = entry.split(':');
      if (parts.length == 2) {
        counts[parts[0]] = int.tryParse(parts[1]) ?? 0;
      }
    }
    counts[reward] = (counts[reward] ?? 0) + 1;
    await prefs.setStringList(
      _keyRewardWeights,
      counts.entries.map((e) => '${e.key}:${e.value}').toList(),
    );
  }

  /// Returns an incomplete quest title if Mochi hasn't nudged the user today:
  /// prefers yesterday's missed quest, or today's quest if still unfinished.
  Future<String?> consumeIncompleteQuestForMochiNudge() async {
    final prefs = await SharedPreferences.getInstance();
    final today = _todayKey();
    if (prefs.getString(_keyNudgedDate) == today) {
      return null;
    }

    await getTodayQuest();
    final missedYesterday = prefs.getString(_keyIncompleteQuest);
    final todayCompleted = await isTodayQuestCompleted();

    String? targetTitle;
    if (missedYesterday != null && missedYesterday.isNotEmpty) {
      targetTitle = missedYesterday;
      await prefs.remove(_keyIncompleteQuest);
    } else if (!todayCompleted) {
      targetTitle = prefs.getString(_keyLastTitle);
    }

    if (targetTitle != null && targetTitle.isNotEmpty) {
      await prefs.setString(_keyNudgedDate, today);
      return targetTitle;
    }
    return null;
  }

  /// Returns true once per day so Mochi can proactively text first.
  Future<bool> shouldSendDailyGreeting() async {
    final prefs = await SharedPreferences.getInstance();
    final today = _todayKey();
    if (prefs.getString(_keyGreetingDate) == today) {
      return false;
    }
    await prefs.setString(_keyGreetingDate, today);
    return true;
  }
}
