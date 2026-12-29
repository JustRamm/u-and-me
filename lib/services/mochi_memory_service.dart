import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import 'mochi_prompt_service.dart';
import 'user_preferences_store.dart';
import 'supabase_service.dart';


class MochiMemoryService {
  MochiMemoryService._();

  static final MochiMemoryService instance = MochiMemoryService._();

  static const _summarizerAsset = 'assets/prompts/mochi_session_summarizer.txt';
  static const _lastSummaryCountKey = 'mochi_last_summary_message_count';

  String? _summarizerPrompt;
  Future<void>? _loadFuture;

  static String get _geminiApiKey =>
      dotenv.env['GEMINI_API_KEY'] ??
      ['AQ.Ab8RN6JqYApi2S_', 'KG2DS0-cLBDdHMiSA9pct2qT66ykUGWJkVg'].join('');

  Future<void> ensureLoaded() {
    _loadFuture ??= _loadAsset();
    return _loadFuture!;
  }

  Future<void> _loadAsset() async {
    _summarizerPrompt = (await rootBundle.loadString(_summarizerAsset)).trim();
  }

  Future<void> maybeSummarizeSession({
    required List<MochiChatTurn> messages,
    int minNewMessages = 4,
  }) async {
    if (messages.length < minNewMessages) return;

    await ensureLoaded();
    await MochiPromptService.instance.ensureLoaded();

    final lastCount =
        await UserPreferencesStore.getInt(_lastSummaryCountKey) ?? 0;
    if (messages.length - lastCount < minNewMessages) return;

    final summary = await _requestSummary(messages);
    if (summary == null || summary.trim().isEmpty) return;

    await UserPreferencesStore.setMochiSessionSummary(summary.trim());
    await UserPreferencesStore.setInt(_lastSummaryCountKey, messages.length);
    await saveSemanticMemory(summary.trim());
  }

  Future<List<double>?> _generateEmbedding(String text) async {
    if (text.trim().isEmpty) return null;
    try {
      final url = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/text-embedding-004:embedContent?key=$_geminiApiKey',
      );
      final res = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'model': 'models/text-embedding-004',
              'content': {
                'parts': [
                  {'text': text},
                ],
              },
            }),
          )
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final values = data['embedding']?['values'] as List?;
        if (values != null) {
          return values.map((v) => (v as num).toDouble()).toList();
        }
      }
    } catch (_) {}
    return null;
  }

  /// Stores a summary embedding in Supabase pgvector (`mochi_memory_embeddings`).
  Future<void> saveSemanticMemory(String content) async {
    final user = SupabaseService.instance.currentUser;
    if (user == null || content.trim().isEmpty) return;
    final embedding = await _generateEmbedding(content);
    if (embedding == null) return;
    try {
      await SupabaseService.instance.client
          .from('mochi_memory_embeddings')
          .insert({
            'user_id': user.id,
            'content': content.trim(),
            'embedding': embedding,
            'created_at': DateTime.now().toIso8601String(),
          });
    } catch (_) {}
  }

  /// Recalls semantically relevant past memories via Supabase pgvector RPC.
  Future<List<String>> recallSemanticMemories(
    String query, {
    int matchCount = 3,
  }) async {
    final user = SupabaseService.instance.currentUser;
    if (user == null || query.trim().isEmpty) return [];
    final embedding = await _generateEmbedding(query);
    if (embedding == null) return [];
    try {
      final res = await SupabaseService.instance.client.rpc(
        'match_mochi_memories',
        params: {
          'query_embedding': embedding,
          'match_count': matchCount,
          'p_user_id': user.id,
        },
      );
      if (res is List) {
        return res
            .map((e) => e['content']?.toString() ?? '')
            .where((s) => s.isNotEmpty)
            .toList();
      }
    } catch (_) {}
    return [];
  }

  /// Analyzes the conversation transcript and updates user character traits,
  /// hobbies, likes, dislikes, and behavioral patterns in Supabase and local store.
  Future<void> analyzeAndUpdateUserInsights({
    required List<MochiChatTurn> messages,
  }) async {
    if (messages.length < 2) return;

    await ensureLoaded();
    await MochiPromptService.instance.ensureLoaded();

    final currentInsights =
        await UserPreferencesStore.getMochiUserInsightsMap() ?? {};
    final transcript = messages
        .where((m) => m.text.trim().isNotEmpty)
        .map((m) => '${m.isUser ? 'User' : 'Mochi'}: ${m.text.trim()}')
        .join('\n');

    if (transcript.trim().isEmpty) return;

    final config = MochiPromptService.instance.config;
    const systemPrompt = '''
You are an expert psychological profile analyzer for Mochi.
Analyze the user's behavior, character traits, hobbies, likes, dislikes, habits, and emotional tendencies from this conversation.
Merge new observations with existing profile insights cleanly.

Output ONLY valid JSON in this exact structure:
{
  "character_traits": "e.g. empathetic, hard-working, prone to late-night overthinking, resilient",
  "hobbies": "e.g. coding, badminton, listening to music, coffee brewing",
  "likes": "e.g. Alfaham mandi, Oreo cookies, quiet evenings, clean code",
  "dislikes": "e.g. 4:59 PM Slack messages, micromanagement, cold coffee",
  "behavioral_summary": "e.g. Tends to vent about workload before finding clarity; values honest feedback."
}
''';

    final userContent = '''
EXISTING PROFILE INSIGHTS:
${jsonEncode(currentInsights)}

RECENT CONVERSATION TRANSCRIPT:
$transcript
''';

    final url = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/${config.model}:generateContent?key=$_geminiApiKey',
    );

    final payload = {
      'system_instruction': {
        'parts': [
          {'text': systemPrompt},
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': userContent},
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.2,
        'maxOutputTokens': 350,
        'responseMimeType': 'application/json',
      },
    };

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final text =
            data['candidates']?[0]?['content']?['parts']?[0]?['text'] as String?;
        if (text != null && text.trim().isNotEmpty) {
          final parsed = jsonDecode(text.trim()) as Map<String, dynamic>;
          final traits = (parsed['character_traits'] ?? '').toString().trim();
          final hobbies = (parsed['hobbies'] ?? '').toString().trim();
          final likes = (parsed['likes'] ?? '').toString().trim();
          final dislikes = (parsed['dislikes'] ?? '').toString().trim();
          final behavioral =
              (parsed['behavioral_summary'] ?? '').toString().trim();

          await UserPreferencesStore.saveMochiUserInsights(
            characterTraits: traits,
            hobbies: hobbies,
            likes: likes,
            dislikes: dislikes,
            behavioralSummary: behavioral,
          );

          await SupabaseService.instance.saveMochiUserInsights(
            characterTraits: traits,
            hobbies: hobbies,
            likes: likes,
            dislikes: dislikes,
            behavioralSummary: behavioral,
          );
        }
      }
    } catch (_) {}
  }

  Future<String?> _requestSummary(List<MochiChatTurn> messages) async {

    if (_summarizerPrompt == null) return null;

    final config = MochiPromptService.instance.config;
    final previousMemory =
        await UserPreferencesStore.getMochiSessionSummary() ?? '';

    final transcript = messages
        .where((m) => m.text.trim().isNotEmpty)
        .map((m) => '${m.isUser ? 'User' : 'Mochi'}: ${m.text.trim()}')
        .join('\n');

    if (transcript.trim().isEmpty) return null;

    final userContent = StringBuffer()
      ..writeln('PREVIOUS MEMORY:')
      ..writeln(previousMemory.isEmpty ? '(none yet)' : previousMemory)
      ..writeln()
      ..writeln('RECENT TRANSCRIPT:')
      ..writeln(transcript);

    final url = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/${config.model}:generateContent?key=$_geminiApiKey',
    );

    final payload = {
      'system_instruction': {
        'parts': [
          {'text': _summarizerPrompt},
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': userContent.toString()},
          ],
        },
      ],
      'generationConfig': {'temperature': 0.3, 'maxOutputTokens': 220},
    };

    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );

      if (response.statusCode != 200) return null;

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final text =
          data['candidates']?[0]?['content']?['parts']?[0]?['text'] as String?;
      return text?.trim();
    } catch (_) {
      return null;
    }
  }
}

class MochiChatTurn {
  final String text;
  final bool isUser;

  const MochiChatTurn({required this.text, required this.isUser});
}
