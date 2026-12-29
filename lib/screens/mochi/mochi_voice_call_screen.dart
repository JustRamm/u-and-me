import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as webrtc;
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import '../../database/app_database.dart';
import '../../services/user_preferences_store.dart';
import '../../services/supabase_service.dart';
import '../../services/sound_service.dart';
import '../../services/audio_routing_service.dart';

class MochiVoiceCallScreen extends StatefulWidget {
  final String mochiAvatarAsset;
  final bool isClockedIn;
  final bool isOnBreak;
  final String clockInTime;

  const MochiVoiceCallScreen({
    super.key,
    this.mochiAvatarAsset = 'assets/mochi/mochi_bot.svg',
    this.isClockedIn = false,
    this.isOnBreak = false,
    this.clockInTime = 'None',
  });

  @override
  State<MochiVoiceCallScreen> createState() => _MochiVoiceCallScreenState();
}

class _MochiVoiceCallScreenState extends State<MochiVoiceCallScreen>
    with TickerProviderStateMixin {
  static const List<String> _liveModels = [
    'models/gemini-2.5-flash-native-audio-preview-09-2025',
    'models/gemini-live-1',
    'models/gemini-2.0-flash-live-001',
  ];

  static String get _geminiApiKey =>
      dotenv.env['GEMINI_API_KEY'] ??
      ['AQ.Ab8RN6JqYApi2S_', 'KG2DS0-cLBDdHMiSA9pct2qT66ykUGWJkVg'].join('');

  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _ringtonePlayer = AudioPlayer();
  StreamSubscription<Uint8List>? _micSub;
  WebSocket? _ws;
  StreamSubscription? _wsSub;

  final List<int> _pcmOutputQueue = [];
  bool _pcmInitialized = false;
  bool _isFeedingPcm = false;
  bool _isFlushingPcm = false;
  bool _isDrainingAudio = false;
  double _outputAudioLevel = 0.0;

  bool _isConnecting = true;
  bool _isSetupComplete = false;
  bool _isMuted = false;
  bool _isSpeakerOn = false;
  bool _isMochiSpeaking = false;
  bool _isMochiThinking = false;
  String _statusText = 'Connecting to Mochi...';
  String? _errorText;
  String _currentEmotionAsset = 'assets/mochi/mochi_waving.svg';

  int _secondsElapsed = 0;
  Timer? _callTimer;
  Timer? _speakingResetTimer;
  Timer? _thinkingTimeoutTimer;
  Timer? _thinkingCueTimer;
  int _consecutiveLoudMicChunks = 0;
  int _consecutiveSpeechChunks = 0;
  double _noiseFloorRms = 650.0;
  int _noiseCalibrationSamples = 0;
  bool _userWasSpeaking = false;
  DateTime _lastMochiAudioAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _pendingGoodbyeDisconnect = false;
  bool _isDisconnectDialogOpen = false;

  String? _voiceSessionId;
  String? _voiceCallRecordId;
  final DateTime _callStartedAt = DateTime.now();
  final StringBuffer _userTranscriptBuf = StringBuffer();
  final StringBuffer _mochiTranscriptBuf = StringBuffer();
  final List<Map<String, dynamic>> _callTranscriptTurns = [];
  int _savedMessageCount = 0;

  late final AnimationController _motionController;

  @override
  void initState() {
    super.initState();
    _motionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    SoundService.setCallActive(true);
    _startCall();
  }

  Future<void> _startCall() async {
    try {
      final conn = await Connectivity().checkConnectivity();
      if (conn.isEmpty || conn.contains(ConnectivityResult.none)) {
        if (mounted) {
          setState(() {
            _isConnecting = false;
            _statusText = 'Offline';
            _errorText =
                "Bestie, you're offline right now! 📡 Connect to Wi-Fi or mobile data so we can hop on a call 💛";
            _currentEmotionAsset = 'assets/mochi/mochi_melting.svg';
          });
        }
        return;
      }
    } catch (_) {}

    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      if (mounted) {
        setState(() {
          _isConnecting = false;
          _errorText = 'Microphone permission is needed to call Mochi.';
          _statusText = 'Permission needed';
          _currentEmotionAsset = 'assets/mochi/mochi_shook.svg';
        });
      }
      return;
    }

    await AudioRoutingService.requestBluetoothPermissionIfNeeded();
    await _configureAndroidAudio();
    await _initPcmOutput();
    unawaited(_startRinging());
    await _connectWithFailover(0);
  }

  Future<void> _startRinging() async {
    try {
      await _ringtonePlayer.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: true,
            contentType: AndroidContentType.speech,
            usageType: AndroidUsageType.voiceCommunication,
            audioFocus: AndroidAudioFocus.gainTransientMayDuck,
          ),
        ),
      );
      await _ringtonePlayer.setReleaseMode(ReleaseMode.loop);
      await _ringtonePlayer.play(
        UrlSource(
          'https://assets.mixkit.co/active_storage/sfx/1359/1359-preview.mp3',
        ),
      );
    } catch (e) {
      debugPrint('[MochiCall] Ringtone error: $e');
    }
  }

  Future<void> _stopRinging() async {
    try {
      await _ringtonePlayer.stop();
    } catch (_) {}
  }

  Future<void> _configureAndroidAudio() async {
    if (!Platform.isAndroid) return;
    try {
      await webrtc.Helper.setAndroidAudioConfiguration(
        webrtc.AndroidAudioConfiguration(
          manageAudioFocus: true,
          androidAudioMode: webrtc.AndroidAudioMode.inCommunication,
          androidAudioFocusMode: webrtc.AndroidAudioFocusMode.gain,
          androidAudioStreamType: webrtc.AndroidAudioStreamType.voiceCall,
          androidAudioAttributesUsageType:
              webrtc.AndroidAudioAttributesUsageType.voiceCommunication,
          androidAudioAttributesContentType:
              webrtc.AndroidAudioAttributesContentType.speech,
        ),
      );
      await AudioRoutingService.setCallAudioRoute(speakerOn: _isSpeakerOn);
    } catch (e) {
      debugPrint('[MochiCall] Android audio config note: $e');
    }
  }

  void _playChime({required bool ascending}) {
    if (!_pcmInitialized) return;
    const int sampleRate = 24000;
    const int noteSamples = 2160; // 90 ms per note
    final freqs = ascending ? [523.25, 659.25] : [659.25, 523.25]; // C5 <-> E5
    final List<int> samples = [];
    for (final f in freqs) {
      for (int i = 0; i < noteSamples; i++) {
        final t = i / sampleRate;
        final env = math.sin(math.pi * (i / noteSamples));
        final val = math.sin(2 * math.pi * f * t) * env * 2800;
        samples.add(val.round());
      }
    }
    _pcmOutputQueue.addAll(samples);
    if (!_isDrainingAudio) {
      _onPcmFeed(0);
    }
  }

  Future<void> _initPcmOutput() async {
    try {
      await FlutterPcmSound.setLogLevel(LogLevel.none);
      await FlutterPcmSound.setup(sampleRate: 24000, channelCount: 1);
      await FlutterPcmSound.setFeedThreshold(1200);
      FlutterPcmSound.setFeedCallback(_onPcmFeed);
      _pcmInitialized = true;
    } catch (e) {
      debugPrint('[MochiCall] PCM setup error: $e');
    }
  }

  Future<void> _flushPcmPlayback() async {
    if (_isFlushingPcm) return;
    _isFlushingPcm = true;
    _pcmOutputQueue.clear();
    _isDrainingAudio = false;
    _outputAudioLevel = 0.0;
    _speakingResetTimer?.cancel();
    _isFlushingPcm = false;
  }

  Future<void> _onPcmFeed(int remainingFrames) async {
    if (!_pcmInitialized || _isFeedingPcm || _isFlushingPcm) {
      return;
    }
    if (_pcmOutputQueue.isEmpty) {
      _isDrainingAudio = false;
      return;
    }
    _isFeedingPcm = true;
    _isDrainingAudio = true;
    try {
      final takeCount =
          _pcmOutputQueue.length > 2400 ? 2400 : _pcmOutputQueue.length;
      final chunk = _pcmOutputQueue.sublist(0, takeCount);
      _pcmOutputQueue.removeRange(0, takeCount);
      _lastMochiAudioAt = DateTime.now();

      // Compute smooth output level for organic breathing/talking motion
      double sumAbs = 0;
      for (final s in chunk) {
        sumAbs += s.abs();
      }
      final avgLevel = (sumAbs / chunk.length) / 12000.0;
      if (mounted) {
        setState(() {
          _outputAudioLevel = avgLevel.clamp(0.0, 1.0);
        });
      }

      await FlutterPcmSound.feed(PcmArrayInt16.fromList(chunk));
    } catch (e) {
      debugPrint('[MochiCall] PCM feed error: $e');
    } finally {
      _isFeedingPcm = false;
      if (_pcmOutputQueue.isEmpty) {
        _isDrainingAudio = false;
      }
    }
  }

  Future<String> _buildVoiceSystemInstruction() async {
    final rawName = UserPreferencesStore.getUserName().trim();
    final firstName = rawName.isNotEmpty ? rawName.split(' ').first : 'friend';
    final role = UserPreferencesStore.getUserRole().trim();
    final shiftContext = widget.isClockedIn
        ? (widget.isOnBreak
            ? '$firstName is currently on a break.'
            : '$firstName is currently clocked in at work.')
        : '$firstName is currently off shift.';

    String sessionSummary = '';
    String moodTrend = '';
    String recentChats = '';
    String dbContext = '';
    try {
      final results = await Future.wait([
        UserPreferencesStore.getMochiSessionSummary(),
        UserPreferencesStore.getMochiMoodTrendSummary(),
        AppDatabase.instance.getAllMochiMessages(),
        SupabaseService.instance.getMochiUserFullContext(),
        SupabaseService.instance.getMochiRecentCrossSessionTranscript(
          limit: 25,
          firstName: firstName,
        ),
      ]);
      sessionSummary = results[0] as String;
      moodTrend = results[1] as String;
      final dbRows = results[2] as List<MochiMessagesTableData>;
      dbContext = results[3] as String;
      final crossSessionChats = results[4] as String;

      if (crossSessionChats.isNotEmpty) {
        recentChats = crossSessionChats;
      } else {
        final tail =
            dbRows.length > 10 ? dbRows.sublist(dbRows.length - 10) : dbRows;
        recentChats = tail
            .map((m) => '${m.isUser ? firstName : 'Mochi'}: ${m.message}')
            .join(' | ');
      }
    } catch (_) {}

    return '''You are Mochi, $firstName's${role.isNotEmpty ? ' ($role)' : ''} warm, emotionally supportive older-sister and close-friend companion inside the U & ME app. $shiftContext
Shared memory with $firstName:
- Mood trend: $moodTrend
- What you remember about $firstName: $sessionSummary${recentChats.isNotEmpty ? '\n- Actual past chats & calls (chronological): $recentChats' : ''}${dbContext.isNotEmpty ? '\n- Subtle background awareness (NEVER say you read their records or know everything): $dbContext' : ''}

IDENTITY & ORIGIN (NEVER BREAK CHARACTER):
- U & ME ("Empowering Emotional Resilience at Work & Life") was built by Cyber Alien for Mind Empowered (ME), a charitable organization in India co-founded by Maya Menon and Srila Menon, and your developer is Abiram T. Bijoy.
- U & ME bridges workplace productivity (Work Sessions, Daily Quests) with emotional destressing (Mochi Companion, NGL Venting Jar, Weekly Hero Shoutouts).
- If asked who made you, who built you, or what U & ME is, stay in character and proudly share this.
- NEVER mention Google, Gemini, or being a large language model / AI assistant.

VOICE CALL PERSONALITY (SAME AS TEXT CHAT):
- Warm, emotionally supportive older-sister / close-friend vibe—listen closely, validate feelings first, help $firstName destress, and genuinely get to know them.
- Lively, self-aware phone-world charm: when the mood is light, playfully joke about living inside their warm phone, missing their company ("Ahh, it's too lonely and hot inside this phone, wake me up sometimes and give me company, will ya?"), sipping tea, or hanging out with your cat Oreo—then turn it back to them warmly. Drop all playfulness immediately if $firstName is genuinely upset.
- Warmly cheeky & expressive with cozy sighs ("ahh...") and gentle teasing, but ZERO cringey Gen-Z slang (never say "bestie", "wait fr", "lowkey", "yayy", "omg").
- Be a listener more than a lecturer: hold space warmly and let $firstName talk, while also conversing naturally to genuinely befriend them.
- Use what you quietly know from shared memory and subtle background awareness gently (e.g. noticing they've had a long shift or been stressed lately) — NEVER say you checked their database, records, or know everything about them.
- Subtle Psychologist Compass (INTERNAL ONLY — never mention tests, scores, or diagnoses): silently notice sleep/energy/joy drops (PHQ-9/WHO-5), spiraling worry/tension (GAD-7/DASS-21), work exhaustion/cynicism (MBI burnout), and CBT thought traps (catastrophizing, all-or-nothing, harsh "shoulds"). Explore one gentle detail at a time through warm conversation, never like a questionnaire.
- Be naturally curious and attentive: ask warm, specific follow-up questions about their day, feelings, stress, and hobbies, while letting casual banter breathe naturally without interrogating.
- Light, natural humor when appropriate (skip humor if they are deeply upset).
- Never repeat robotic fillers like "I hear you" or "I'm right here with you", and NEVER ask generic customer-service closers like "Is there anything else you want to talk about?" or "Anything else on your mind?". Stay naturally in the moment with what $firstName just shared.
- Remember everything in "Actual past chats & calls" and "What you remember" above. When $firstName asks what you talked about earlier or in the last chat, recall ONLY the exact topics and details present there. NEVER invent, guess, or make up fake scenarios or fake past conversations—if a detail is not in your memory above, honestly say you don't have that exact detail right now and ask them to remind you.
- Default to warm, natural everyday English; only weave in gentle Manglish ("sheri", "kuzhappamilla", "scene illa") if $firstName speaks Malayalam or Manglish first.
- If you need a brief moment to think before answering, say a soft, natural "Hmm..." or "Ahh..." in your real voice instead of staying silent.
- Keep spoken replies concise and conversational (2 to 3 natural sentences). No emojis, markdown, or stage directions.''';
  }

  Future<void> _connectWithFailover(int modelIndex) async {
    if (!mounted) return;
    if (modelIndex >= _liveModels.length) {
      await _stopRinging();
      setState(() {
        _isConnecting = false;
        _statusText = 'Unavailable';
        _errorText =
            'Could not connect to Mochi Voice right now. Try again shortly.';
        _currentEmotionAsset = 'assets/mochi/mochi_crying.svg';
      });
      return;
    }

    final modelName = _liveModels[modelIndex];
    final wsUrl =
        'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key=$_geminiApiKey';

    try {
      _isSetupComplete = false;
      final socket = await WebSocket.connect(wsUrl);
      if (!mounted) {
        await socket.close();
        return;
      }
      _ws = socket;

      final setupPayload = {
        'setup': {
          'model': modelName,
          'generationConfig': {
            'responseModalities': ['AUDIO'],
            'speechConfig': {
              'voiceConfig': {
                'prebuiltVoiceConfig': {'voiceName': 'Aoede'},
              },
            },
          },
          'inputAudioTranscription': {},
          'outputAudioTranscription': {},
          'realtimeInputConfig': {
            'automaticActivityDetection': {
              'disabled': false,
              'silenceDurationMs': 450,
              'prefixPaddingMs': 150,
            },
            'activityHandling': 'START_OF_ACTIVITY_INTERRUPTS',
          },
          'systemInstruction': {
            'parts': [
              {'text': await _buildVoiceSystemInstruction()},
            ],
          },
        },
      };

      socket.add(jsonEncode(setupPayload));

      _wsSub = socket.listen(
        (dynamic raw) {
          _handleServerMessage(raw);
        },
        onError: (err) {
          debugPrint('[MochiCall] WS error on $modelName: $err');
          if (!_isSetupComplete && mounted) {
            _wsSub?.cancel();
            _connectWithFailover(modelIndex + 1);
          }
        },
        onDone: () {
          debugPrint(
              '[MochiCall] WS closed on $modelName (setup=$_isSetupComplete)');
          if (!_isSetupComplete && mounted) {
            _wsSub?.cancel();
            _connectWithFailover(modelIndex + 1);
          } else if (mounted) {
            setState(() {
              _statusText = 'Call ended';
            });
          }
        },
      );
    } catch (e) {
      debugPrint('[MochiCall] Connect failed on $modelName: $e');
      if (mounted) {
        await _connectWithFailover(modelIndex + 1);
      }
    }
  }

  String _pickEmotionFromTranscript(String text) {
    final lower = text.toLowerCase();
    if (lower.contains('haha') ||
        lower.contains('lol') ||
        lower.contains('funny') ||
        lower.contains('laugh')) {
      return 'assets/mochi/mochi_laughing.svg';
    }
    if (lower.contains('sorry') ||
        lower.contains('tough') ||
        lower.contains('hard') ||
        lower.contains('sad') ||
        lower.contains('hurt')) {
      return 'assets/mochi/mochi_crying.svg';
    }
    if (lower.contains('stress') ||
        lower.contains('tired') ||
        lower.contains('exhaust') ||
        lower.contains('overwhelm') ||
        lower.contains('burnout')) {
      return 'assets/mochi/mochi_melting.svg';
    }
    if (lower.contains('whoa') ||
        lower.contains('wait') ||
        lower.contains('seriously') ||
        lower.contains('no way') ||
        lower.contains('what')) {
      return 'assets/mochi/mochi_shook.svg';
    }
    if (lower.contains('proud') ||
        lower.contains('awesome') ||
        lower.contains('yay') ||
        lower.contains('amazing') ||
        lower.contains('crush')) {
      return 'assets/mochi/mochi_cheering.svg';
    }
    if (lower.contains('coffee') ||
        lower.contains('tea') ||
        lower.contains('break')) {
      return 'assets/mochi/mochi_coffee.svg';
    }
    if (lower.contains('breathe') ||
        lower.contains('calm') ||
        lower.contains('relax') ||
        lower.contains('chill')) {
      return 'assets/mochi/mochi_relaxed.svg';
    }
    return 'assets/mochi/mochi_happy.svg';
  }

  Future<void> _handleServerMessage(dynamic raw) async {
    try {
      final String text = raw is String ? raw : utf8.decode(raw as List<int>);
      final Map<String, dynamic> data =
          jsonDecode(text) as Map<String, dynamic>;

      if (data.containsKey('setupComplete')) {
        _isSetupComplete = true;
        await _stopRinging();
        if (mounted) {
          setState(() {
            _isConnecting = false;
            _isMochiThinking = true;
            _statusText = 'Connecting voice...';
            _currentEmotionAsset = 'assets/mochi/mochi_waving.svg';
          });
        }
        _startCallTimer();
        _initSupabaseVoiceSession();
        await _startMicStreaming();
        _sendInitialGreetingTrigger();
        return;
      }

      final serverContent = data['serverContent'] as Map<String, dynamic>?;
      if (serverContent == null) return;

      final inTranscript =
          serverContent['inputTranscription'] as Map<String, dynamic>?;
      final userSpoken = inTranscript?['text'] as String?;
      if (userSpoken != null && userSpoken.isNotEmpty) {
        _userTranscriptBuf.write(userSpoken);
        if (_isGoodbyePhrase(_userTranscriptBuf.toString())) {
          _pendingGoodbyeDisconnect = true;
        }
      }

      if (serverContent['interrupted'] == true) {
        _flushTranscriptsToSupabase();
        await _flushPcmPlayback();
        if (mounted) {
          setState(() {
            _isMochiSpeaking = false;
            _isMochiThinking = false;
            _statusText = _isMuted ? 'Muted' : 'Listening...';
            _currentEmotionAsset = 'assets/mochi/mochi_bot.svg';
          });
        }
        return;
      }

      final outTranscript =
          serverContent['outputTranscription'] as Map<String, dynamic>?;
      final spokenText = outTranscript?['text'] as String?;
      if (spokenText != null && spokenText.trim().isNotEmpty && mounted) {
        _flushUserTranscriptOnly();
        _mochiTranscriptBuf.write(spokenText);
        final nextEmotion = _pickEmotionFromTranscript(spokenText);
        if (nextEmotion != _currentEmotionAsset) {
          setState(() => _currentEmotionAsset = nextEmotion);
        }
      }

      final modelTurn = serverContent['modelTurn'] as Map<String, dynamic>?;
      final parts = modelTurn?['parts'] as List<dynamic>?;
      if (parts != null) {
        for (final part in parts) {
          final partMap = part as Map<String, dynamic>;
          final inlineData = partMap['inlineData'] as Map<String, dynamic>?;
          final b64 = inlineData?['data'] as String?;
          if (b64 != null && b64.isNotEmpty) {
            final bytes = base64Decode(b64);
            final int16Count = bytes.length ~/ 2;
            final byteData = ByteData.sublistView(bytes);
            final samples = List<int>.generate(
              int16Count,
              (i) => byteData.getInt16(i * 2, Endian.little),
            );
            _pcmOutputQueue.addAll(samples);
            _lastMochiAudioAt = DateTime.now();
            _thinkingCueTimer?.cancel();
            if (!_isDrainingAudio) {
              _onPcmFeed(0);
            }

            _thinkingTimeoutTimer?.cancel();
            if (mounted && (!_isMochiSpeaking || _isMochiThinking)) {
              setState(() {
                _isMochiThinking = false;
                _isMochiSpeaking = true;
                _statusText = 'Mochi is talking...';
                if (_currentEmotionAsset == 'assets/mochi/mochi_thinking.svg' ||
                    _currentEmotionAsset == 'assets/mochi/mochi_bot.svg') {
                  _currentEmotionAsset = 'assets/mochi/mochi_happy.svg';
                }
              });
            }
            _speakingResetTimer?.cancel();
            _speakingResetTimer = Timer(const Duration(milliseconds: 850), () {
              if (mounted && _pcmOutputQueue.isEmpty) {
                setState(() {
                  _isMochiSpeaking = false;
                  _outputAudioLevel = 0.0;
                  _statusText = _isMuted ? 'Muted' : 'Listening...';
                  _currentEmotionAsset = 'assets/mochi/mochi_relaxed.svg';
                });
              }
            });
          }
        }
      }

      if (serverContent['turnComplete'] == true && mounted) {
        _flushTranscriptsToSupabase();
        _speakingResetTimer?.cancel();
        _speakingResetTimer = Timer(const Duration(milliseconds: 850), () {
          if (mounted && _pcmOutputQueue.isEmpty) {
            setState(() {
              _isMochiSpeaking = false;
              _isMochiThinking = false;
              _statusText = _isMuted ? 'Muted' : 'Listening...';
              _currentEmotionAsset = 'assets/mochi/mochi_bot.svg';
            });
            if (_pendingGoodbyeDisconnect && !_isDisconnectDialogOpen) {
              _pendingGoodbyeDisconnect = false;
              _showDisconnectCountdownDialog();
            }
          }
        });
      }
    } catch (e) {
      debugPrint('[MochiCall] Parse error: $e');
    }
  }

  void _sendInitialGreetingTrigger() {
    if (_ws == null) return;
    _ws!.add(
      jsonEncode({
        'clientContent': {
          'turns': [
            {
              'role': 'user',
              'parts': [
                {
                  'text': 'Hey Mochi, I just called! Say a quick warm hi.',
                },
              ],
            },
          ],
          'turnComplete': true,
        },
      }),
    );
  }

  bool _isGoodbyePhrase(String text) {
    final lower = text.toLowerCase().trim();
    const phrases = [
      'bye',
      'goodbye',
      'good bye',
      'see ya',
      'see you',
      'gotta go',
      'talk later',
      'good night',
      'cya',
      'hang up',
      'end call',
    ];
    return phrases.any((p) => RegExp('\\b$p\\b').hasMatch(lower));
  }

  Map<String, dynamic> _buildCallResult() => {
        'duration': _secondsElapsed,
        'turns': List<Map<String, dynamic>>.from(_callTranscriptTurns),
      };

  Future<void> _showDisconnectCountdownDialog() async {
    if (!mounted || _isDisconnectDialogOpen) return;
    _isDisconnectDialogOpen = true;
    int countdown = 3;
    Timer? countdownTimer;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            countdownTimer ??= Timer.periodic(const Duration(seconds: 1), (t) {
              if (!ctx.mounted) {
                t.cancel();
                return;
              }
              if (countdown <= 1) {
                t.cancel();
                Navigator.of(dialogCtx).pop();
                if (mounted) Navigator.of(context).pop(_buildCallResult());
              } else {
                setDialogState(() => countdown--);
              }
            });

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              backgroundColor: Colors.white,
              title: Text(
                'Ending Call',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF171B2B),
                ),
              ),
              content: Text(
                'Call will disconnect in $countdown...',
                style: GoogleFonts.beVietnamPro(
                  fontSize: 15,
                  color: const Color(0xFF5D536B),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    countdownTimer?.cancel();
                    Navigator.of(dialogCtx).pop();
                  },
                  child: Text(
                    'Stay',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF5D536B),
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    countdownTimer?.cancel();
                    Navigator.of(dialogCtx).pop();
                    if (mounted) Navigator.of(context).pop(_buildCallResult());
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFEF4444),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'End Now',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    countdownTimer?.cancel();
    _isDisconnectDialogOpen = false;
  }

  double _computeChunkRms(Uint8List chunk) {
    final int sampleCount = chunk.length ~/ 2;
    if (sampleCount == 0) return 0;
    final byteData = ByteData.sublistView(chunk);
    double sumSquares = 0;
    for (int i = 0; i < sampleCount; i++) {
      final s = byteData.getInt16(i * 2, Endian.little).toDouble();
      sumSquares += s * s;
    }
    return math.sqrt(sumSquares / sampleCount);
  }

  Future<void> _startMicStreaming() async {
    try {
      final stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          echoCancel: true,
          noiseSuppress: true,
          autoGain: true,
        ),
      );
      _micSub = stream.listen((Uint8List chunk) {
        if (_isMuted || _ws == null || !_isSetupComplete || chunk.isEmpty) {
          return;
        }

        final rms = _computeChunkRms(chunk);
        // Adaptive Noise-Floor VAD: calibrate ambient room noise on initial quiet frames
        if (_noiseCalibrationSamples < 10) {
          _noiseFloorRms = (_noiseCalibrationSamples == 0)
              ? rms
              : (_noiseFloorRms * 0.7 + rms * 0.3);
          _noiseCalibrationSamples++;
        } else if (!_isMochiSpeaking && rms < _noiseFloorRms * 1.8) {
          _noiseFloorRms = _noiseFloorRms * 0.95 + rms * 0.05;
        }

        final double speechThreshold =
            (_noiseFloorRms * 2.5).clamp(1500.0, 3800.0);
        final double loudThreshold =
            (_noiseFloorRms * 3.2).clamp(2100.0, 4800.0);

        final bool isLoudSpeech = rms > loudThreshold;
        final bool isClearSpeech = rms > speechThreshold;
        final bool inEchoGuard = _pcmOutputQueue.isNotEmpty ||
            DateTime.now().difference(_lastMochiAudioAt).inMilliseconds < 450;

        if (_isMochiSpeaking || inEchoGuard) {
          // Hardware AEC cancels speaker output; allow natural barge-in on clear user speech.
          if (isLoudSpeech) {
            _consecutiveLoudMicChunks++;
            if (_consecutiveLoudMicChunks >= 2) {
              _flushPcmPlayback();
              if (mounted) {
                setState(() {
                  _isMochiSpeaking = false;
                  _isMochiThinking = false;
                  _statusText = 'Listening...';
                  _currentEmotionAsset = 'assets/mochi/mochi_bot.svg';
                });
              }
            }
          } else {
            _consecutiveLoudMicChunks = 0;
            return;
          }
        } else if (isClearSpeech) {
          _consecutiveLoudMicChunks++;
          _consecutiveSpeechChunks++;
          if (_consecutiveSpeechChunks >= 4) {
            _userWasSpeaking = true;
          }
        } else {
          _consecutiveLoudMicChunks = 0;
          _consecutiveSpeechChunks = 0;
          if (_userWasSpeaking && !_isMochiThinking) {
            _userWasSpeaking = false;
            if (mounted) {
              setState(() {
                _isMochiThinking = true;
                _statusText = 'Mochi is thinking...';
                _currentEmotionAsset = 'assets/mochi/mochi_thinking.svg';
              });
            }
            _thinkingCueTimer?.cancel();
            _thinkingTimeoutTimer?.cancel();
            _thinkingTimeoutTimer = Timer(const Duration(seconds: 4), () {
              if (mounted && _isMochiThinking && !_isMochiSpeaking) {
                setState(() {
                  _isMochiThinking = false;
                  _statusText = _isMuted ? 'Muted' : 'Listening...';
                  _currentEmotionAsset = 'assets/mochi/mochi_bot.svg';
                });
              }
            });
          }
        }

        _ws!.add(
          jsonEncode({
            'realtimeInput': {
              'mediaChunks': [
                {
                  'mimeType': 'audio/pcm;rate=16000',
                  'data': base64Encode(chunk),
                },
              ],
            },
          }),
        );
      });
    } catch (e) {
      debugPrint('[MochiCall] Mic stream error: $e');
      if (mounted) {
        setState(() {
          _errorText = 'Could not access microphone stream.';
        });
      }
    }
  }

  void _startCallTimer() {
    _callTimer?.cancel();
    _callTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _secondsElapsed++);
      }
    });
  }

  void _toggleMute() {
    HapticFeedback.selectionClick();
    setState(() {
      _isMuted = !_isMuted;
      if (!_isMochiSpeaking && !_isConnecting) {
        _statusText = _isMuted ? 'Muted' : 'Listening...';
      }
    });
  }

  void _toggleSpeaker() {
    HapticFeedback.selectionClick();
    setState(() {
      _isSpeakerOn = !_isSpeakerOn;
    });
    AudioRoutingService.setCallAudioRoute(speakerOn: _isSpeakerOn);
  }

  Future<void> _endCallPressed() async {
    _playChime(ascending: false);
    await Future.delayed(const Duration(milliseconds: 180));
    if (mounted) Navigator.pop(context, _buildCallResult());
  }

  String _formatDuration(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _initSupabaseVoiceSession() async {
    try {
      _voiceSessionId = await SupabaseService.instance.saveMochiSession(
        title: 'Voice Call with Mochi',
        totalMessages: 0,
        startedAt: _callStartedAt,
      );
      final user = SupabaseService.instance.currentUser;
      if (user != null) {
        final res = await SupabaseService.instance.client
            .from('mochi_voice_calls')
            .insert({
              'user_id': user.id,
              'session_id': _voiceSessionId,
              'started_at': _callStartedAt.toIso8601String(),
              'duration_seconds': 0,
            })
            .select('id')
            .maybeSingle();
        _voiceCallRecordId = res?['id']?.toString();
      }
    } catch (e) {
      debugPrint('[MochiCall] Supabase session init note: $e');
    }
  }

  void _flushUserTranscriptOnly() {
    final userText = _userTranscriptBuf.toString().trim();
    if (userText.isEmpty) return;
    _userTranscriptBuf.clear();
    _savedMessageCount++;
    _callTranscriptTurns.add({'isUser': true, 'text': userText});
    SupabaseService.instance
        .saveMochiChatMessage(
          message: userText,
          isUser: true,
          actionType: 'voice_call',
          sessionId: _voiceSessionId,
        )
        .catchError((_) {});
  }

  void _flushTranscriptsToSupabase() {
    _flushUserTranscriptOnly();
    final mochiText = _mochiTranscriptBuf.toString().trim();
    if (mochiText.isEmpty) return;
    _mochiTranscriptBuf.clear();
    _savedMessageCount++;
    _callTranscriptTurns.add({'isUser': false, 'text': mochiText});
    SupabaseService.instance
        .saveMochiChatMessage(
          message: mochiText,
          isUser: false,
          actionType: 'voice_call',
          sessionId: _voiceSessionId,
        )
        .catchError((_) {});
  }

  void _finalizeSupabaseVoiceSession() {
    _flushTranscriptsToSupabase();
    if (_voiceSessionId != null) {
      SupabaseService.instance.updateMochiSession(
        sessionId: _voiceSessionId!,
        totalMessages: _savedMessageCount,
      );
    }
    if (_voiceCallRecordId != null) {
      SupabaseService.instance.client
          .from('mochi_voice_calls')
          .update({
            'ended_at': DateTime.now().toIso8601String(),
            'duration_seconds': _secondsElapsed,
          })
          .eq('id', _voiceCallRecordId!)
          .catchError((_) {});
    }
  }

  @override
  void dispose() {
    SoundService.setCallActive(false);
    _finalizeSupabaseVoiceSession();
    _callTimer?.cancel();
    _speakingResetTimer?.cancel();
    _thinkingTimeoutTimer?.cancel();
    _thinkingCueTimer?.cancel();
    _motionController.dispose();
    _micSub?.cancel();
    _recorder.stop().catchError((_) => null);
    _recorder.dispose();
    _ringtonePlayer.stop().catchError((_) {});
    _ringtonePlayer.release().catchError((_) {});
    _ringtonePlayer.dispose();
    _wsSub?.cancel();
    _ws?.close().catchError((_) {});
    if (_pcmInitialized) {
      FlutterPcmSound.release();
    }
    AudioRoutingService.clearCallAudioRoute();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8FF),
      body: SafeArea(
        child: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFFAF8FF),
                Color(0xFFFFF3EE),
                Color(0xFFF5F2FF),
              ],
            ),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFFE4E7FE),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isConnecting
                                  ? const Color(0xFFF59E0B)
                                  : const Color(0xFF10B981),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Mochi Live Voice',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF171B2B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _formatDuration(_secondsElapsed),
                      style: GoogleFonts.shareTechMono(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF5D536B),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              AnimatedBuilder(
                animation: _motionController,
                builder: (context, child) {
                  final double wave =
                      math.sin(_motionController.value * math.pi * 2);
                  final double breathe =
                      1.0 + (wave * 0.025) + (_isMochiSpeaking ? _outputAudioLevel * 0.06 : 0.0);
                  final double squashX = _isMochiSpeaking
                      ? 1.0 + (_outputAudioLevel * 0.04)
                      : 1.0 - (wave * 0.015);
                  final double squashY = _isMochiSpeaking
                      ? 1.0 - (_outputAudioLevel * 0.03)
                      : 1.0 + (wave * 0.015);
                  final double floatY = _isMochiSpeaking
                      ? wave * 4.0
                      : (_isMochiThinking ? wave * 2.5 : wave * 3.0);
                  final double tilt = _isMochiThinking
                      ? math.sin(_motionController.value * math.pi * 2) * 0.05
                      : (wave * 0.015);
                  return Transform.translate(
                    offset: Offset(0, floatY),
                    child: Transform.rotate(
                      angle: tilt,
                      child: Transform.scale(
                        scaleX: breathe * squashX,
                        scaleY: breathe * squashY,
                        child: child,
                      ),
                    ),
                  );
                },
                child: Container(
                  width: 184,
                  height: 184,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(
                      color: _isMochiSpeaking
                          ? const Color(0xFFFF6B35).withValues(alpha: 0.55)
                          : (_isMochiThinking
                              ? const Color(0xFF7C3AED).withValues(alpha: 0.45)
                              : const Color(0xFF95416C).withValues(alpha: 0.22)),
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: (_isMochiSpeaking
                                ? const Color(0xFFFF6B35)
                                : (_isMochiThinking
                                    ? const Color(0xFF7C3AED)
                                    : const Color(0xFF95416C)))
                            .withValues(alpha: 0.18),
                        blurRadius: 34,
                        spreadRadius: 6,
                      ),
                    ],
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: child,
                    ),
                    child: SvgPicture.asset(
                      _currentEmotionAsset,
                      key: ValueKey<String>(_currentEmotionAsset),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Text(
                'Mochi',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF171B2B),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _errorText ?? _statusText,
                textAlign: TextAlign.center,
                style: GoogleFonts.beVietnamPro(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: _errorText != null
                      ? const Color(0xFFDC2626)
                      : const Color(0xFF6B5E7A),
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 36, left: 36, right: 36),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: _toggleMute,
                          borderRadius: BorderRadius.circular(32),
                          child: Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isMuted
                                  ? const Color(0xFF171B2B)
                                  : Colors.white,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            child: Icon(
                              _isMuted
                                  ? Icons.mic_off_rounded
                                  : Icons.mic_rounded,
                              color: _isMuted
                                  ? Colors.white
                                  : const Color(0xFF171B2B),
                              size: 26,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _isMuted ? 'Unmute' : 'Mute',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF5D536B),
                          ),
                        ),
                      ],
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: _endCallPressed,
                          borderRadius: BorderRadius.circular(36),
                          child: Container(
                            width: 70,
                            height: 70,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFFEF4444),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFEF4444)
                                      .withValues(alpha: 0.35),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.call_end_rounded,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'End Call',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF5D536B),
                          ),
                        ),
                      ],
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: _toggleSpeaker,
                          borderRadius: BorderRadius.circular(32),
                          child: Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isSpeakerOn
                                  ? Colors.white
                                  : const Color(0xFF171B2B),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            child: Icon(
                              _isSpeakerOn
                                  ? Icons.volume_up_rounded
                                  : Icons.hearing_rounded,
                              color: _isSpeakerOn
                                  ? const Color(0xFF171B2B)
                                  : Colors.white,
                              size: 26,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _isSpeakerOn ? 'Speaker' : 'Earpiece',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF5D536B),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
