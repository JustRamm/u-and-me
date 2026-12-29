import 'dart:io';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/supabase_service.dart';
import '../../services/sound_service.dart';
import 'call_screen.dart';
import 'chat_settings_screen.dart';
import '../../services/offline_sync_service.dart';
import '../../theme/app_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import '../../utils/sentence_capitalization_formatter.dart';

class DirectChatScreen extends StatefulWidget {
  final Map<String, dynamic> teammate;

  const DirectChatScreen({super.key, required this.teammate});

  @override
  State<DirectChatScreen> createState() => _DirectChatScreenState();
}

class _DirectChatScreenState extends State<DirectChatScreen>
    with WidgetsBindingObserver {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _messageFocusNode = FocusNode();
  final List<Map<String, dynamic>> _messages = [];

  // Reply functionality state
  Map<String, dynamic>? _replyingToMessage;

  // Currently staged attachment preview before sending
  Map<String, dynamic>? _stagedAttachment;
  bool _isPlayingVoice = false;
  String? _playingVoiceKey;
  bool _isRecordingVoice = false;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;
  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _voicePlayer = AudioPlayer();
  String? _currentRecordingPath;
  StreamSubscription<void>? _voiceCompleteSub;
  final bool _isTeammateTyping = false;
  bool _isPartnerClockedIn = false;
  String? _partnerAvatarUrl;

  RealtimeChannel? _chatChannel;
  bool _isMuted = false;
  bool _isBlocked = false;

  Future<void> _toggleMute() async {
    final name = (widget.teammate['name'] ?? 'Teammate').toString();
    final newMuted = !_isMuted;
    setState(() => _isMuted = newMuted);
    await SupabaseService.instance.setChatMuted(name, newMuted);
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isMuted
              ? 'Muted notifications for $name'
              : 'Unmuted notifications for $name',
          style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
        ),
        backgroundColor: const Color(0xFF2D3142),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _confirmBlockUser() {
    final name = widget.teammate['name'] ?? 'Teammate';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: const Color(0xFF171B2B),
        title: Text(
          _isBlocked ? 'Unblock $name?' : 'Block $name?',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            color: Colors.white,
            fontSize: 18,
          ),
        ),
        content: Text(
          _isBlocked
              ? 'You will be able to send and receive messages with $name again.'
              : 'They will not be able to message or call you on Happy Desk.',
          style: GoogleFonts.plusJakartaSans(
            color: const Color(0xFF9CA3AF),
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white60,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _isBlocked
                  ? const Color(0xFF00C49A)
                  : const Color(0xFFDC2626),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final newBlocked = !_isBlocked;
              setState(() => _isBlocked = newBlocked);
              await SupabaseService.instance.setUserBlocked(
                name.toString(),
                newBlocked,
              );
              if (!mounted) return;
              ScaffoldMessenger.of(context).hideCurrentSnackBar();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    _isBlocked
                        ? '$name has been blocked'
                        : '$name has been unblocked',
                  ),
                  backgroundColor: _isBlocked
                      ? const Color(0xFFDC2626)
                      : const Color(0xFF00C49A),
                ),
              );
            },
            child: Text(
              _isBlocked ? 'Unblock' : 'Block',
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteChat() {
    final name = widget.teammate['name'] ?? 'Teammate';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: const Color(0xFF171B2B),
        title: Text(
          'Delete Chat?',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            color: Colors.white,
            fontSize: 18,
          ),
        ),
        content: Text(
          'This will permanently delete all messages in your conversation with $name.',
          style: GoogleFonts.plusJakartaSans(
            color: const Color(0xFF9CA3AF),
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white60,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await SupabaseService.instance.deleteDirectMessageConversation(
                partnerName: name,
              );
              if (!mounted) return;
              Navigator.pop(context);
            },
            child: Text(
              'Delete',
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _messageFocusNode.addListener(_onFocusChange);
    SoundService.playMessageOpenSound();
    _loadChatPreferences();
    _loadSupabaseMessages();
    _subscribeToMessages();
  }

  Future<void> _loadChatPreferences() async {
    final name = (widget.teammate['name'] ?? 'Teammate').toString();
    final muted = await SupabaseService.instance.isChatMuted(name);
    final blocked = await SupabaseService.instance.isUserBlocked(name);
    if (mounted) {
      setState(() {
        _isMuted = muted;
        _isBlocked = blocked;
      });
    }
  }

  void _onFocusChange() {
    if (_messageFocusNode.hasFocus) {
      _scrollToBottom(animate: true, delayMs: 150);
    }
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    if (bottomInset > 0) {
      _scrollToBottom(animate: true, delayMs: 100);
    }
  }

  void _scrollToBottom({bool animate = true, int delayMs = 100}) {
    Future.delayed(Duration(milliseconds: delayMs), () {
      if (!mounted || !_scrollController.hasClients) return;
      final maxScroll = _scrollController.position.maxScrollExtent;
      if (animate) {
        _scrollController.animateTo(
          maxScroll,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(maxScroll);
      }
    });
  }

  Map<String, dynamic> _parseMessageContent(String rawText) {
    if (rawText.startsWith('[reply:')) {
      final endIdx = rawText.indexOf(']\n');
      if (endIdx != -1) {
        final meta = rawText.substring(7, endIdx);
        final firstColon = meta.indexOf(':');
        if (firstColon != -1) {
          final replySender = meta.substring(0, firstColon);
          final replyQuoted = meta.substring(firstColon + 1);
          final cleanText = rawText.substring(endIdx + 2);
          return {
            'text': cleanText,
            'replyTo': {'sender': replySender, 'text': replyQuoted},
          };
        }
      }
    }
    return {'text': rawText};
  }

  void _subscribeToMessages() {
    final partnerName = (widget.teammate['name'] ?? 'Teammate')
        .toString()
        .trim();
    _chatChannel = SupabaseService.instance.subscribeToDirectMessages(
      partnerName: partnerName,
      onNewMessage: (msgData) {
        if (!mounted) return;
        final sender = (msgData['sender_name'] as String? ?? '').trim();
        final rawText = msgData['message'] ?? '';
        final parsed = _parseMessageContent(rawText);
        final text = parsed['text'] as String? ?? '';
        final isUser = sender.toLowerCase() != partnerName.toLowerCase();

        // Avoid adding duplicate messages if we already showed it locally when sending
        final isDuplicate = _messages.any(
          (m) =>
              m['text'] == text &&
              m['isUser'] == isUser &&
              (m['time'] == 'Now' ||
                  m['time'] ==
                      (msgData['created_at'] != null
                          ? msgData['created_at']
                                .toString()
                                .split('T')
                                .last
                                .substring(0, 5)
                          : '')),
        );

        if (!isDuplicate) {
          setState(() {
            _messages.add({
              'text': text,
              if (parsed['replyTo'] != null) 'replyTo': parsed['replyTo'],
              'isUser': isUser,
              'time': msgData['created_at'] != null
                  ? msgData['created_at']
                        .toString()
                        .split('T')
                        .last
                        .substring(0, 5)
                  : 'Now',
              'status': msgData['is_read'] == true ? 'read' : 'delivered',
              ..._parseMediaAttachmentFields(
                text,
                msgData['media_url']?.toString(),
              ),
            });
          });
          _scrollToBottom(animate: true, delayMs: 50);
        } else {
          // Update status of our local message to delivered/read
          setState(() {
            final idx = _messages.indexWhere(
              (m) =>
                  m['text'] == text &&
                  m['isUser'] == isUser &&
                  m['status'] == 'sent',
            );
            if (idx != -1) {
              _messages[idx]['status'] = msgData['is_read'] == true
                  ? 'read'
                  : 'delivered';
            }
          });
        }
      },
    );
  }

  Future<void> _loadSupabaseMessages() async {
    final name = (widget.teammate['name'] ?? 'Teammate').toString().trim();
    await SupabaseService.instance.markDirectMessagesAsRead(name);

    final cleanName = name.toLowerCase();
    try {
      final teammates = await SupabaseService.instance.getCompanyTeammates();
      final partnerProfile = teammates.firstWhere(
        (t) => (t['name'] as String? ?? '').trim().toLowerCase() == cleanName,
        orElse: () => {},
      );
      if (partnerProfile.isNotEmpty && mounted) {
        setState(() {
          _isPartnerClockedIn = partnerProfile['is_clocked_in'] == true;
          final av = (partnerProfile['avatar_url'] as String? ?? '').trim();
          if (av.isNotEmpty) {
            _partnerAvatarUrl = av;
          }
        });
      }
    } catch (_) {}

    final dbMessages = await SupabaseService.instance.getDirectMessages();
    if (dbMessages.isNotEmpty) {
      final filtered = dbMessages.where((m) {
        final sender = (m['sender_name'] as String? ?? '').trim().toLowerCase();
        final receiver = (m['receiver_name'] as String? ?? '')
            .trim()
            .toLowerCase();
        return sender == cleanName || receiver == cleanName;
      }).toList();

      if (filtered.isNotEmpty && mounted) {
        setState(() {
          _messages.clear();
          for (var m in filtered) {
            final isRead = m['is_read'] == true;
            final sender = (m['sender_name'] as String? ?? '')
                .trim()
                .toLowerCase();
            final rawText = m['message'] ?? '';
            final parsed = _parseMessageContent(rawText);

            _messages.add({
              'text': parsed['text'] ?? '',
              if (parsed['replyTo'] != null) 'replyTo': parsed['replyTo'],
              'isUser': sender != cleanName,
              'time': m['created_at'] != null
                  ? m['created_at'].toString().split('T').last.substring(0, 5)
                  : 'Now',
              'status': isRead ? 'read' : 'delivered',
              ..._parseMediaAttachmentFields(
                parsed['text'] ?? '',
                m['media_url']?.toString(),
              ),
            });
          }
        });
        _scrollToBottom(animate: false, delayMs: 150);
      }
    }
  }

  Map<String, dynamic> _parseMediaAttachmentFields(
    String text,
    String? mediaUrl,
  ) {
    if (mediaUrl == null || mediaUrl.isEmpty) {
      if (text.startsWith('🎙 Voice Note')) {
        final match = RegExp(r'\((\d+:\d+)\)').firstMatch(text);
        return {
          'attachmentType': 'voice',
          'voiceDuration': match?.group(1) ?? '0:01',
        };
      }
      return {};
    }
    final lower = mediaUrl.toLowerCase().split('?').first;
    final isAudio =
        text.startsWith('🎙 Voice Note') ||
        lower.endsWith('.m4a') ||
        lower.endsWith('.aac') ||
        lower.endsWith('.mp3') ||
        lower.endsWith('.wav') ||
        lower.endsWith('.ogg');
    if (isAudio) {
      final match = RegExp(r'\((\d+:\d+)\)').firstMatch(text);
      return {
        'attachmentType': 'voice',
        'attachmentUrl': mediaUrl,
        'voiceDuration': match?.group(1) ?? '0:01',
      };
    }
    return {'attachmentType': 'image', 'attachmentUrl': mediaUrl};
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _messageFocusNode.removeListener(_onFocusChange);
    _messageFocusNode.dispose();
    _scrollController.dispose();
    _recordingTimer?.cancel();
    _voiceCompleteSub?.cancel();
    _audioRecorder.dispose();
    _voicePlayer.dispose();
    if (_chatChannel != null) {
      SupabaseService.instance.client.removeChannel(_chatChannel!);
    }
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _startVoiceRecording() async {
    HapticFeedback.mediumImpact();
    SoundService.playClickSound();

    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Microphone permission is required to record voice notes.',
            ),
            backgroundColor: Color(0xFFDC2626),
          ),
        );
      }
      return;
    }

    try {
      final tempDir = await getTemporaryDirectory();
      final filePath =
          '${tempDir.path}${Platform.pathSeparator}voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
        ),
        path: filePath,
      );
      _currentRecordingPath = filePath;

      if (!mounted) return;
      setState(() {
        _isRecordingVoice = true;
        _recordingSeconds = 0;
        _stagedAttachment = null;
      });
      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (mounted) {
          setState(() {
            _recordingSeconds++;
          });
        }
      });
    } catch (e) {
      debugPrint('[VoiceNote] Start recording error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not start recording: $e'),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    }
  }

  Future<void> _cancelVoiceRecording() async {
    HapticFeedback.lightImpact();
    _recordingTimer?.cancel();
    try {
      await _audioRecorder.stop();
      if (_currentRecordingPath != null) {
        final f = File(_currentRecordingPath!);
        if (await f.exists()) {
          await f.delete();
        }
      }
    } catch (_) {}
    _currentRecordingPath = null;
    if (mounted) {
      setState(() {
        _isRecordingVoice = false;
        _recordingSeconds = 0;
      });
    }
  }

  Future<void> _sendVoiceRecording() async {
    if (_isBlocked) {
      await _cancelVoiceRecording();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Unblock ${widget.teammate['name'] ?? 'this user'} to send voice notes.',
            ),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
      return;
    }
    _recordingTimer?.cancel();
    HapticFeedback.mediumImpact();
    SoundService.playMessageSentSound();

    String? recordedPath;
    try {
      recordedPath = await _audioRecorder.stop();
    } catch (e) {
      debugPrint('[VoiceNote] Stop recording error: $e');
    }
    recordedPath ??= _currentRecordingPath;
    _currentRecordingPath = null;

    final int sec = _recordingSeconds > 0 ? _recordingSeconds : 1;
    final int minutes = sec ~/ 60;
    final int remainingSec = sec % 60;
    final String formattedDuration =
        '$minutes:${remainingSec.toString().padLeft(2, '0')}';
    final name = widget.teammate['name'] ?? 'Teammate';
    final labelText = '🎙 Voice Note ($formattedDuration)';

    final Map<String, dynamic> msgEntry = {
      'text': labelText,
      'isUser': true,
      'time': 'Now',
      'status': 'sent',
      'attachmentType': 'voice',
      'attachmentName': 'voice_note.m4a',
      'voiceDuration': formattedDuration,
      'localPath': ?recordedPath,
    };

    if (mounted) {
      setState(() {
        _messages.add(msgEntry);
        _isRecordingVoice = false;
        _recordingSeconds = 0;
      });
      _scrollToBottom(animate: true, delayMs: 50);
    }

    String? publicUrl;
    if (recordedPath != null && await File(recordedPath).exists()) {
      publicUrl = await SupabaseService.instance.uploadChatAttachment(
        File(recordedPath),
      );
      if (publicUrl != null && mounted) {
        setState(() {
          msgEntry['attachmentUrl'] = publicUrl;
        });
      }
    }

    try {
      await SupabaseService.instance.sendDirectMessage(
        receiverName: name,
        message: labelText,
        mediaUrl: publicUrl,
      );
    } catch (_) {}
  }

  bool _isUploadingAttachment = false;

  void _stageAttachment(Map<String, dynamic> attachment) {
    setState(() {
      _stagedAttachment = attachment;
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1920,
      );
      if (image == null) return;

      setState(() {
        _isUploadingAttachment = true;
      });

      final file = File(image.path);
      final String? publicUrl = await SupabaseService.instance
          .uploadChatAttachment(file);

      final double fileSizeMb = (await file.length()) / (1024 * 1024);
      final String sizeStr = '${fileSizeMb.toStringAsFixed(1)} MB';

      if (mounted) {
        setState(() {
          _isUploadingAttachment = false;
        });
      }

      _stageAttachment({
        'type': 'image',
        'name': image.name,
        'url': publicUrl ?? image.path,
        'localPath': image.path,
        'size': sizeStr,
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploadingAttachment = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to pick image: $e',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
            ),
            backgroundColor: const Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _pickDocument() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return;
      final PlatformFile pFile = result.files.first;
      if (pFile.path == null) return;

      setState(() {
        _isUploadingAttachment = true;
      });

      final file = File(pFile.path!);
      final String? publicUrl = await SupabaseService.instance
          .uploadChatAttachment(file);

      final double fileSizeMb = pFile.size / (1024 * 1024);
      final String sizeStr = fileSizeMb < 0.1
          ? '${(pFile.size / 1024).toStringAsFixed(0)} KB'
          : '${fileSizeMb.toStringAsFixed(1)} MB';

      if (mounted) {
        setState(() {
          _isUploadingAttachment = false;
        });
      }

      _stageAttachment({
        'type': 'file',
        'name': pFile.name,
        'url': publicUrl ?? pFile.path,
        'localPath': pFile.path,
        'size': sizeStr,
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploadingAttachment = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to pick document: $e',
              style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
            ),
            backgroundColor: const Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _sendMessage() async {
    if (_isBlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unblock ${widget.teammate['name'] ?? 'this user'} to send messages.',
          ),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
      return;
    }
    final text = _messageController.text.trim();
    if (text.isEmpty && _stagedAttachment == null) return;

    HapticFeedback.lightImpact();
    SoundService.playMessageSentSound();
    final name = widget.teammate['name'] ?? 'Teammate';
    final String? mediaUrl = _stagedAttachment != null
        ? _stagedAttachment!['url']
        : null;

    final Map<String, dynamic>? currentReply = _replyingToMessage;
    String outgoingText = text;
    if (currentReply != null) {
      final rSender = currentReply['sender'] ?? 'Teammate';
      final rText = (currentReply['text'] as String? ?? '').replaceAll(
        '\n',
        ' ',
      );
      outgoingText = '[reply:$rSender:$rText]\n$text';
    }

    setState(() {
      _messages.add({
        'text': text,
        'replyTo': ?currentReply,
        'isUser': true,
        'time': 'Now',
        'status': 'sent',
        if (_stagedAttachment != null)
          'attachmentType': _stagedAttachment!['type'],
        if (_stagedAttachment != null)
          'attachmentName': _stagedAttachment!['name'],
        if (_stagedAttachment != null)
          'attachmentSize': _stagedAttachment!['size'],
        if (_stagedAttachment != null)
          'attachmentUrl': _stagedAttachment!['url'],
        if (_stagedAttachment != null)
          'attachmentLocalPath': _stagedAttachment!['localPath'],
      });
      _stagedAttachment = null;
      _replyingToMessage = null;
    });

    _messageController.clear();
    _scrollToBottom(animate: true, delayMs: 50);

    try {
      await SupabaseService.instance.sendDirectMessage(
        receiverName: name,
        message: outgoingText,
        mediaUrl: mediaUrl,
      );
      if (mounted) {
        setState(() {
          _messages.last['status'] = 'delivered';
        });
      }
    } catch (e, stack) {
      final String errorDetails = '$e\n\nStacktrace:\n$stack';
      debugPrint(
        '[DirectChatScreen] Error sending direct message: $errorDetails',
      );

      await OfflineSyncService.instance.enqueueAction(
        actionType: 'send_message',
        payload: {
          'receiver_name': name,
          'message': text,
          'media_url': mediaUrl,
        },
      );

      if (mounted) {
        setState(() {
          _messages.last['status'] = 'sent';
        });

        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Failed to send message live',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFFDC2626), // Error Red
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 7),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            action: SnackBarAction(
              label: 'View More',
              textColor: const Color(0xFFFFD8CC),
              onPressed: () => _showErrorDiagnosticsModal(
                context,
                e.toString(),
                errorDetails,
              ),
            ),
          ),
        );
      }
    }
  }

  void _showErrorDiagnosticsModal(
    BuildContext context,
    String shortErr,
    String fullDetails, {
    String title = 'Message Delivery Error',
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(modalContext).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.bug_report_rounded,
                          color: Color(0xFFDC2626),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        title,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF171B2B),
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.grey),
                    onPressed: () => Navigator.pop(modalContext),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Diagnostic Details:',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                constraints: const BoxConstraints(maxHeight: 220),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B), // Dark terminal blue
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    fullDetails,
                    style: GoogleFonts.firaCode(
                      fontSize: 11.5,
                      color: const Color(0xFFF8FAFC),
                      height: 1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: fullDetails));
                    Navigator.pop(modalContext);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Error details copied to clipboard!',
                          style: GoogleFonts.plusJakartaSans(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        backgroundColor: const Color(0xFF10B981),
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFC84B1A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: Text(
                    'Copy Diagnostics',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.teammate['name'] ?? 'David Kim';
    final role = widget.teammate['role'] ?? 'Frontend Architect';
    final avatar = (_partnerAvatarUrl != null && _partnerAvatarUrl!.isNotEmpty)
        ? _partnerAvatarUrl!
        : (widget.teammate['avatar'] as String? ??
              widget.teammate['avatar_url'] as String? ??
              '');
    final isOnline =
        _isPartnerClockedIn || (widget.teammate['is_clocked_in'] == true);

    return Scaffold(
      backgroundColor: const Color(0xFFFAF8FF),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Color(0xFF2D3142),
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: GestureDetector(
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    ChatSettingsScreen(teammate: widget.teammate),
              ),
            );
            _loadChatPreferences();
          },
          child: Row(
            children: [
              Stack(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: const Color(0xFFFFDBD0),
                    child:
                        (avatar.startsWith('http') ||
                            (avatar.isNotEmpty && File(avatar).existsSync()))
                        ? ClipOval(
                            child: avatar.startsWith('http')
                                ? Image.network(
                                    avatar,
                                    fit: BoxFit.cover,
                                    width: 36,
                                    height: 36,
                                    errorBuilder:
                                        (context, error, stackTrace) => Text(
                                          name.isNotEmpty
                                              ? name[0].toUpperCase()
                                              : '?',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: const Color(0xFFAB3500),
                                          ),
                                        ),
                                  )
                                : Image.file(
                                    File(avatar),
                                    fit: BoxFit.cover,
                                    width: 36,
                                    height: 36,
                                    errorBuilder:
                                        (context, error, stackTrace) => Text(
                                          name.isNotEmpty
                                              ? name[0].toUpperCase()
                                              : '?',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: const Color(0xFFAB3500),
                                          ),
                                        ),
                                  ),
                          )
                        : Text(
                            name.isNotEmpty ? name[0].toUpperCase() : '?',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFFAB3500),
                            ),
                          ),
                  ),
                  if (isOnline)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: const Color(0xFF00C49A),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF2D3142),
                      ),
                    ),
                    Text(
                      role,
                      style: GoogleFonts.beVietnamPro(
                        fontSize: 11.5,
                        color: const Color(0xFF4A4E69),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Audio Call',
            onPressed: () async {
              final receiverId = widget.teammate['id']?.toString() ?? '';
              final partnerName =
                  widget.teammate['name']?.toString() ?? 'Teammate';
              Map<String, dynamic>? callRes;
              try {
                callRes = await SupabaseService.instance.createCallInvite(
                  receiverId: receiverId,
                  isVideo: false,
                  receiverName: partnerName,
                );
                if (!context.mounted) return;
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CallScreen(
                      teammate: {...widget.teammate, 'avatar': avatar},
                      isVideoCall: false,
                      callInviteData: callRes,
                    ),
                  ),
                );
              } catch (e, stack) {
                final String errorDetails = '$e\n\nStacktrace:\n$stack';
                debugPrint(
                  '[DirectChatScreen] Error starting voice call: $errorDetails',
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Failed to initiate voice call',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      backgroundColor: const Color(0xFFDC2626),
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 7),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      action: SnackBarAction(
                        label: 'View More',
                        textColor: const Color(0xFFFFD8CC),
                        onPressed: () => _showErrorDiagnosticsModal(
                          context,
                          e.toString(),
                          errorDetails,
                          title: 'Voice Call Error',
                        ),
                      ),
                    ),
                  );
                }
              }
            },
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: Color(0xFFFFF0EB),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.phone_rounded,
                color: Color(0xFFAB3500),
                size: 18,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Video Call',
            onPressed: () async {
              final receiverId = widget.teammate['id']?.toString() ?? '';
              final partnerName =
                  widget.teammate['name']?.toString() ?? 'Teammate';
              Map<String, dynamic>? callRes;
              try {
                callRes = await SupabaseService.instance.createCallInvite(
                  receiverId: receiverId,
                  isVideo: true,
                  receiverName: partnerName,
                );
                if (!context.mounted) return;
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CallScreen(
                      teammate: {...widget.teammate, 'avatar': avatar},
                      isVideoCall: true,
                      callInviteData: callRes,
                    ),
                  ),
                );
              } catch (e, stack) {
                final String errorDetails = '$e\n\nStacktrace:\n$stack';
                debugPrint(
                  '[DirectChatScreen] Error starting video call: $errorDetails',
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Failed to initiate video call',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      backgroundColor: const Color(0xFFDC2626),
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 7),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      action: SnackBarAction(
                        label: 'View More',
                        textColor: const Color(0xFFFFD8CC),
                        onPressed: () => _showErrorDiagnosticsModal(
                          context,
                          e.toString(),
                          errorDetails,
                          title: 'Video Call Error',
                        ),
                      ),
                    ),
                  );
                }
              }
            },
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: Color(0xFFF3F2FF),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.videocam_rounded,
                color: Color(0xFF95416C),
                size: 18,
              ),
            ),
          ),
          PopupMenuButton<String>(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: Color(0xFFFAF9F8),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.more_vert_rounded,
                color: Color(0xFF2D3142),
                size: 20,
              ),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            color: const Color(0xFF171B2B),
            onSelected: (val) {
              if (val == 'mute') _toggleMute();
              if (val == 'block') _confirmBlockUser();
              if (val == 'delete') _confirmDeleteChat();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'mute',
                child: Row(
                  children: [
                    Icon(
                      _isMuted
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_off_rounded,
                      color: const Color(0xFFFF9E7A),
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _isMuted ? 'Unmute Notifications' : 'Mute Notifications',
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'block',
                child: Row(
                  children: [
                    Icon(
                      _isBlocked
                          ? Icons.check_circle_outline_rounded
                          : Icons.block_rounded,
                      color: const Color(0xFFFF99C8),
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _isBlocked ? 'Unblock Teammate' : 'Block Teammate',
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(height: 1),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    const Icon(
                      Icons.delete_outline_rounded,
                      color: Color(0xFFDC2626),
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Delete Chat',
                      style: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFFEF4444),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          // Messages Feed with Subtle Mochi & Office Doodle Wallpaper
          Expanded(
            child: CustomPaint(
              painter: _DoodleWallpaperPainter(),
              child: RefreshIndicator(
                color: const Color(0xFFFF6B35),
                backgroundColor: Colors.white,
                onRefresh: () async {
                  await Future.delayed(const Duration(milliseconds: 1000));
                },
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(20),
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  itemCount: _messages.length + (_isTeammateTyping ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (_isTeammateTyping && index == _messages.length) {
                      return _buildTypingIndicatorBubble();
                    }
                    final msg = _messages[index];
                    final isUser = msg['isUser'] == true;
                    final partnerName = widget.teammate['name'] ?? 'Teammate';
                    final msgKey = 'msg_${index}_${msg['time']}_${msg['text']}';

                    return Dismissible(
                      key: Key(msgKey),
                      direction: DismissDirection.startToEnd,
                      confirmDismiss: (direction) async {
                        HapticFeedback.mediumImpact();
                        setState(() {
                          _replyingToMessage = {
                            'sender': isUser ? 'You' : partnerName,
                            'text': (msg['text'] as String? ?? '').isNotEmpty
                                ? msg['text']
                                : (msg['attachmentType'] != null
                                      ? '[${msg['attachmentType']}]'
                                      : 'Message'),
                          };
                        });
                        _messageFocusNode.requestFocus();
                        return false;
                      },
                      background: Container(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.only(left: 16),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(
                                color: Color(0xFFFFF0EB),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.reply_rounded,
                                color: Color(0xFFFF6B35),
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                      child: GestureDetector(
                        onLongPress: () => _showContextMenuForMessage(
                          context,
                          msg,
                          isUser,
                          index,
                        ),
                        child: Align(
                          alignment: isUser
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            constraints: BoxConstraints(
                              minWidth: 44,
                              maxWidth:
                                  MediaQuery.of(context).size.width * 0.75,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              gradient: isUser
                                  ? const LinearGradient(
                                      colors: [
                                        Color(0xFFFF6B35),
                                        Color(0xFFFF8552),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    )
                                  : null,
                              color: isUser ? null : Colors.white,
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(18),
                                topRight: const Radius.circular(18),
                                bottomLeft: Radius.circular(isUser ? 18 : 4),
                                bottomRight: Radius.circular(isUser ? 4 : 18),
                              ),
                              border: isUser
                                  ? null
                                  : Border.all(color: const Color(0xFFE4E7FE)),
                              boxShadow: [
                                BoxShadow(
                                  color: isUser
                                      ? const Color(0x33FF6B35)
                                      : Colors.black.withValues(alpha: 0.03),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: _buildMessageContent(msg, isUser),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),

          // WhatsApp style Reply Preview Banner
          _buildReplyPreviewBanner(),

          // Uploading Attachment Progress Banner
          if (_isUploadingAttachment)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: const Color(0xFFFFF0EB),
              child: Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFFFF6B35),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Uploading attachment to Supabase...',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFFF6B35),
                    ),
                  ),
                ],
              ),
            ),

          // Staged Attachment Preview Bar (if an item is selected to send)
          if (_stagedAttachment != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: const Color(0xFFF3F2FF),
              child: Row(
                children: [
                  Icon(
                    _stagedAttachment!['type'] == 'file'
                        ? Icons.insert_drive_file_rounded
                        : _stagedAttachment!['type'] == 'image'
                        ? Icons.image_rounded
                        : Icons.mic_rounded,
                    color: const Color(0xFFFF6B35),
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Attachment: ${_stagedAttachment!['name'] ?? 'Media Item'}',
                      style: GoogleFonts.beVietnamPro(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF2D3142),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _stagedAttachment = null;
                      });
                    },
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
            ),

          // Bottom Input Bar — Switches to Live WhatsApp/Instagram Voice Recording Bar when recording!
          if (_isRecordingVoice)
            _buildVoiceRecordingBar()
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFE4E7FE))),
              ),
              child: SafeArea(
                child: Row(
                  children: [
                    // Attachment (+) Upward Dropdown Menu
                    _buildAttachmentDropdown(),

                    const SizedBox(width: 8),

                    // Text Field Input Container with Mic Icon on Chat Placeholder
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.only(left: 16, right: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFAF8FF),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: const Color(0xFFE4E7FE)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _messageController,
                                focusNode: _messageFocusNode,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                autocorrect: true,
                                enableSuggestions: true,
                                keyboardType: TextInputType.multiline,
                                minLines: 1,
                                maxLines: 4,
                                inputFormatters: [
                                  SentenceCapitalizationFormatter(),
                                ],
                                style: GoogleFonts.beVietnamPro(fontSize: 14),
                                onTap: () {
                                  SystemChannels.textInput.invokeMethod(
                                    'TextInput.show',
                                  );
                                  _scrollToBottom(animate: true, delayMs: 150);
                                },
                                decoration: InputDecoration(
                                  hintText: 'Type your message...',
                                  hintStyle: GoogleFonts.beVietnamPro(
                                    fontSize: 13.5,
                                    color: const Color(0xFF8D7168),
                                  ),
                                  border: InputBorder.none,
                                ),
                                onSubmitted: (_) => _sendMessage(),
                              ),
                            ),

                            // Voice Note Mic Icon Button directly on Chat Placeholder!
                            IconButton(
                              tooltip: 'Record Voice Note',
                              onPressed: _startVoiceRecording,
                              icon: const Icon(
                                Icons.mic_rounded,
                                color: Color(0xFFFF6B35),
                                size: 22,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    // Send Button
                    GestureDetector(
                      onTap: _sendMessage,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFF6B35),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.send_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildReplyPreviewBanner() {
    if (_replyingToMessage == null) return const SizedBox.shrink();
    final replySender = _replyingToMessage!['sender'] ?? 'Teammate';
    final replyText = _replyingToMessage!['text'] as String? ?? 'Message';
    final isUserReply = replySender == 'You';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE4E7FE)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 36,
            decoration: BoxDecoration(
              color: isUserReply
                  ? const Color(0xFFFF6B35)
                  : const Color(0xFF00C49A),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Replying to $replySender',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isUserReply
                        ? const Color(0xFFFF6B35)
                        : const Color(0xFF00C49A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  replyText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.beVietnamPro(
                    fontSize: 13,
                    color: const Color(0xFF4A4E69),
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () {
              setState(() {
                _replyingToMessage = null;
              });
            },
            child: const Padding(
              padding: EdgeInsets.all(4.0),
              child: Icon(
                Icons.close_rounded,
                size: 18,
                color: Color(0xFF8D7168),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showContextMenuForMessage(
    BuildContext context,
    Map<String, dynamic> msg,
    bool isUser,
    int index,
  ) {
    final partnerName = widget.teammate['name'] ?? 'Teammate';
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFDEE1F8),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(
                  Icons.reply_rounded,
                  color: Color(0xFFFF6B35),
                ),
                title: Text(
                  'Reply',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _replyingToMessage = {
                      'sender': isUser ? 'You' : partnerName,
                      'text': (msg['text'] as String? ?? '').isNotEmpty
                          ? msg['text']
                          : (msg['attachmentType'] != null
                                ? '[${msg['attachmentType']}]'
                                : 'Message'),
                    };
                  });
                  _messageFocusNode.requestFocus();
                },
              ),
              if ((msg['text'] as String? ?? '').isNotEmpty)
                ListTile(
                  leading: const Icon(
                    Icons.copy_rounded,
                    color: Color(0xFF4A4E69),
                  ),
                  title: Text(
                    'Copy Text',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    Clipboard.setData(ClipboardData(text: msg['text']));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Message copied to clipboard',
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuotedReplyBox(Map<String, dynamic> replyTo, bool isUser) {
    final rSender = replyTo['sender'] as String? ?? 'Teammate';
    final rText = replyTo['text'] as String? ?? '';
    final isUserReply = rSender == 'You';

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isUser
            ? Colors.black.withValues(alpha: 0.18)
            : const Color(0xFFF3F2FF),
        borderRadius: BorderRadius.circular(10),
        border: Border(
          left: BorderSide(
            color: isUser
                ? Colors.white.withValues(alpha: 0.9)
                : (isUserReply
                      ? const Color(0xFFFF6B35)
                      : const Color(0xFF00C49A)),
            width: 3,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            rSender,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: isUser
                  ? Colors.white
                  : (isUserReply
                        ? const Color(0xFFFF6B35)
                        : const Color(0xFF00C49A)),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            rText,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.beVietnamPro(
              fontSize: 12,
              color: isUser
                  ? Colors.white.withValues(alpha: 0.88)
                  : const Color(0xFF4A4E69),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageContent(Map<String, dynamic> msg, bool isUser) {
    final text = msg['text'] as String? ?? '';
    final attachmentType = msg['attachmentType'];
    final hasText = text.isNotEmpty;
    final timeStr = msg['time'] as String? ?? '';
    final replyTo = msg['replyTo'] as Map<String, dynamic>?;

    final timestampWidget = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          timeStr,
          style: GoogleFonts.beVietnamPro(
            fontSize: 10,
            color: isUser
                ? Colors.white.withValues(alpha: 0.78)
                : const Color(0xFF8D7168),
            fontWeight: FontWeight.w500,
          ),
        ),
        if (isUser) ...[
          const SizedBox(width: 3),
          _buildStatusIcon(msg['status'] ?? 'sent'),
        ],
      ],
    );

    final Widget? replyWidget = replyTo != null
        ? _buildQuotedReplyBox(replyTo, isUser)
        : null;

    if (replyWidget != null || attachmentType != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: isUser
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          ?replyWidget,
          if (hasText) ...[
            Text(
              text,
              style: GoogleFonts.beVietnamPro(
                fontSize: 14,
                color: isUser ? Colors.white : const Color(0xFF2D3142),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 6),
          ],
          if (attachmentType == 'file') _buildFileBubble(msg, isUser),
          if (attachmentType == 'image') _buildImageBubble(msg, isUser),
          if (attachmentType == 'voice') _buildVoiceBubble(msg, isUser),
          const SizedBox(height: 4),
          Align(alignment: Alignment.bottomRight, child: timestampWidget),
        ],
      );
    }

    final bool isShortText = text.length <= 32 && !text.contains('\n');

    if (isShortText) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Flexible(
            child: Text(
              text,
              style: GoogleFonts.beVietnamPro(
                fontSize: 14,
                color: isUser ? Colors.white : const Color(0xFF2D3142),
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(bottom: 1),
            child: timestampWidget,
          ),
        ],
      );
    } else {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: GoogleFonts.beVietnamPro(
              fontSize: 14,
              color: isUser ? Colors.white : const Color(0xFF2D3142),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 3),
          Align(alignment: Alignment.bottomRight, child: timestampWidget),
        ],
      );
    }
  }

  /// File Document Attachment Card
  Widget _buildFileBubble(Map<String, dynamic> msg, bool isUser) {
    final fileName = msg['attachmentName'] as String? ?? 'Document.pdf';
    final fileSize = msg['attachmentSize'] as String? ?? 'Document';

    IconData fileIcon = Icons.insert_drive_file_rounded;
    final ext = fileName.split('.').last.toLowerCase();
    if (ext == 'pdf') fileIcon = Icons.picture_as_pdf_rounded;
    if (['doc', 'docx'].contains(ext)) fileIcon = Icons.description_rounded;
    if (['xls', 'xlsx'].contains(ext)) fileIcon = Icons.table_chart_rounded;
    if (['zip', 'rar'].contains(ext)) fileIcon = Icons.folder_zip_rounded;
    if (['mp3', 'wav', 'aac'].contains(ext)) {
      fileIcon = Icons.audiotrack_rounded;
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isUser
            ? Colors.white.withValues(alpha: 0.18)
            : const Color(0xFFFAF8FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isUser
              ? Colors.white.withValues(alpha: 0.3)
              : const Color(0xFFE4E7FE),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isUser ? Colors.white : const Color(0xFFFF6B35),
              shape: BoxShape.circle,
            ),
            child: Icon(
              fileIcon,
              color: isUser ? const Color(0xFFFF6B35) : Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fileName,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isUser ? Colors.white : const Color(0xFF2D3142),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  fileSize,
                  style: GoogleFonts.beVietnamPro(
                    fontSize: 11,
                    color: isUser ? Colors.white70 : const Color(0xFF8D7168),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            Icons.file_present_rounded,
            color: isUser ? Colors.white : const Color(0xFFFF6B35),
            size: 20,
          ),
        ],
      ),
    );
  }

  /// Image Media Preview Card
  Widget _buildImageBubble(Map<String, dynamic> msg, bool isUser) {
    final url = msg['attachmentUrl'] as String? ?? '';
    final localPath = msg['attachmentLocalPath'] as String? ?? '';

    Widget imageWidget;
    if (url.startsWith('http')) {
      imageWidget = Image.network(
        url,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            height: 180,
            color: const Color(0xFFF3F2FF),
            child: const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFFFF6B35),
                ),
              ),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          if (localPath.isNotEmpty && File(localPath).existsSync()) {
            return Image.file(File(localPath), fit: BoxFit.cover);
          }
          return Container(
            height: 140,
            color: const Color(0xFFF3F2FF),
            padding: const EdgeInsets.all(12),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.broken_image_rounded,
                    color: Color(0xFFFF6B35),
                    size: 28,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Image Attachment',
                    style: GoogleFonts.beVietnamPro(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } else if (localPath.isNotEmpty && File(localPath).existsSync()) {
      imageWidget = Image.file(File(localPath), fit: BoxFit.cover);
    } else {
      imageWidget = Container(
        height: 140,
        color: const Color(0xFFF3F2FF),
        child: const Center(
          child: Icon(Icons.image_rounded, color: Color(0xFFFF6B35), size: 28),
        ),
      );
    }

    return GestureDetector(
      onTap: () {
        showDialog(
          context: context,
          builder: (ctx) => Dialog.fullscreen(
            backgroundColor: Colors.black,
            child: Stack(
              children: [
                Center(
                  child: InteractiveViewer(
                    child: url.startsWith('http')
                        ? Image.network(url)
                        : (localPath.isNotEmpty && File(localPath).existsSync()
                              ? Image.file(File(localPath))
                              : const SizedBox.shrink()),
                  ),
                ),
                Positioned(
                  top: 40,
                  right: 20,
                  child: IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(maxHeight: 220, minHeight: 120),
          width: double.infinity,
          child: imageWidget,
        ),
      ),
    );
  }

  /// Voice Note Player Card
  Future<void> _toggleVoicePlayback(Map<String, dynamic> msg) async {
    final String key =
        msg['attachmentUrl']?.toString() ??
        msg['localPath']?.toString() ??
        '${msg['time']}_${msg['voiceDuration']}';

    if (_isPlayingVoice && _playingVoiceKey == key) {
      await _voicePlayer.stop();
      if (mounted) {
        setState(() {
          _isPlayingVoice = false;
          _playingVoiceKey = null;
        });
      }
      return;
    }

    final localPath = msg['localPath']?.toString();
    final remoteUrl = msg['attachmentUrl']?.toString();

    Source? source;
    if (localPath != null &&
        localPath.isNotEmpty &&
        await File(localPath).exists()) {
      source = DeviceFileSource(localPath);
    } else if (remoteUrl != null && remoteUrl.isNotEmpty) {
      source = UrlSource(remoteUrl);
    }

    if (source == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Audio file is unavailable for this voice note.'),
            backgroundColor: Color(0xFF2D3142),
          ),
        );
      }
      return;
    }

    _voiceCompleteSub ??= _voicePlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _isPlayingVoice = false;
          _playingVoiceKey = null;
        });
      }
    });

    try {
      await _voicePlayer.stop();
      await _voicePlayer.play(source);
      if (mounted) {
        setState(() {
          _isPlayingVoice = true;
          _playingVoiceKey = key;
        });
      }
    } catch (e) {
      debugPrint('[VoiceNote] Playback error: $e');
      if (mounted) {
        setState(() {
          _isPlayingVoice = false;
          _playingVoiceKey = null;
        });
      }
    }
  }

  Widget _buildVoiceBubble(Map<String, dynamic> msg, bool isUser) {
    final duration = msg['voiceDuration'] ?? '0:01';
    final String key =
        msg['attachmentUrl']?.toString() ??
        msg['localPath']?.toString() ??
        '${msg['time']}_${msg['voiceDuration']}';
    final bool isThisPlaying = _isPlayingVoice && _playingVoiceKey == key;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isUser
            ? Colors.white.withValues(alpha: 0.18)
            : const Color(0xFFFAF8FF),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: () => _toggleVoicePlayback(msg),
            icon: Icon(
              isThisPlaying
                  ? Icons.pause_circle_filled_rounded
                  : Icons.play_circle_fill_rounded,
              color: isUser ? Colors.white : const Color(0xFFFF6B35),
              size: 32,
            ),
          ),
          const SizedBox(width: 4),
          // Waveform bars simulation
          Row(
            children: List.generate(12, (index) {
              final heights = [
                12.0,
                20.0,
                14.0,
                26.0,
                18.0,
                30.0,
                16.0,
                24.0,
                12.0,
                20.0,
                28.0,
                14.0,
              ];
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                width: 3,
                height: heights[index % heights.length],
                decoration: BoxDecoration(
                  color: isUser ? Colors.white70 : const Color(0xFFFF6B35),
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            }),
          ),
          const SizedBox(width: 10),
          Text(
            duration,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isUser ? Colors.white : const Color(0xFF2D3142),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusIcon(String status) {
    if (status == 'sent') {
      return const Icon(Icons.check_rounded, size: 13, color: Colors.white60);
    } else if (status == 'delivered') {
      return const Icon(
        Icons.done_all_rounded,
        size: 13,
        color: Colors.white60,
      );
    } else {
      // 'read'
      return const Icon(
        Icons.done_all_rounded,
        size: 13,
        color: Color(0xFF64FBCE),
      );
    }
  }

  Widget _buildTypingIndicatorBubble() {
    final name = widget.teammate['name'] ?? 'Teammate';
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(20),
          ),
          border: Border.all(color: const Color(0xFFE4E7FE)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$name is typing',
              style: GoogleFonts.beVietnamPro(
                fontSize: 13,
                color: const Color(0xFF8D7168),
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(width: 8),
            const _BouncingDots(),
          ],
        ),
      ),
    );
  }

  Widget _buildAttachmentDropdown() {
    return PopupMenuButton<String>(
      tooltip: 'Attach Content',
      offset: const Offset(0, -170),
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFE4E7FE)),
      ),
      color: Colors.white,
      onSelected: (value) {
        HapticFeedback.lightImpact();
        if (value == 'gallery') {
          _pickImage(ImageSource.gallery);
        } else if (value == 'camera') {
          _pickImage(ImageSource.camera);
        } else if (value == 'file') {
          _pickDocument();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'gallery',
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF0EB),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.photo_library_rounded,
                  color: Color(0xFFFF6B35),
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Photo Gallery',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF2D3142),
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'camera',
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Color(0xFFFFF0F7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.camera_alt_rounded,
                  color: Color(0xFF95416C),
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Take Photo',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF2D3142),
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'file',
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Color(0xFFE6FAF5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.insert_drive_file_rounded,
                  color: Color(0xFF00C49A),
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Document / File',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF2D3142),
                ),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: const BoxDecoration(
          color: Color(0xFFFAF8FF),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.add_rounded,
          color: Color(0xFFFF6B35),
          size: 24,
        ),
      ),
    );
  }

  Widget _buildVoiceRecordingBar() {
    final int minutes = _recordingSeconds ~/ 60;
    final int seconds = _recordingSeconds % 60;
    final String timeStr = '$minutes:${seconds.toString().padLeft(2, '0')}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE4E7FE))),
      ),
      child: SafeArea(
        child: Row(
          children: [
            // Trash / Cancel Recording Button
            IconButton(
              tooltip: 'Cancel recording',
              onPressed: _cancelVoiceRecording,
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Color(0xFFFEE2E2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.delete_outline_rounded,
                  color: Color(0xFFDC2626),
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 8),

            // Live Recording Visualizer Box (Pulsing Red Dot, Time Counter, Animated Waveform)
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0EB),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFFFD8CC)),
                ),
                child: Row(
                  children: [
                    const _PulsingRedDot(),
                    const SizedBox(width: 8),
                    Text(
                      timeStr,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFAB3500),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: List.generate(8, (index) {
                          return _LiveWaveformBar(index: index);
                        }),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),

            // Send Voice Note Button
            GestureDetector(
              onTap: _sendVoiceRecording,
              child: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: Color(0xFFFF6B35),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.send_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DoodlePoint {
  final double xRatio;
  final double yRatio;
  final double rotation;
  final double scale;
  final int type;

  const _DoodlePoint({
    required this.xRatio,
    required this.yRatio,
    required this.rotation,
    required this.scale,
    required this.type,
  });
}

class _PulsingRedDot extends StatefulWidget {
  const _PulsingRedDot();

  @override
  State<_PulsingRedDot> createState() => _PulsingRedDotState();
}

class _PulsingRedDotState extends State<_PulsingRedDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: 0.3 + (_controller.value * 0.7),
          child: Container(
            width: 10,
            height: 10,
            decoration: const BoxDecoration(
              color: Color(0xFFDC2626),
              shape: BoxShape.circle,
            ),
          ),
        );
      },
    );
  }
}

class _LiveWaveformBar extends StatefulWidget {
  final int index;
  const _LiveWaveformBar({required this.index});

  @override
  State<_LiveWaveformBar> createState() => _LiveWaveformBarState();
}

class _LiveWaveformBarState extends State<_LiveWaveformBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 400 + (widget.index * 120) % 500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final double baseHeight = 6.0 + ((widget.index * 5) % 12);
        final double currentHeight = baseHeight + (_controller.value * 14.0);
        return Container(
          width: 3,
          height: currentHeight.clamp(6.0, 22.0),
          decoration: BoxDecoration(
            color: const Color(0xFFFF6B35),
            borderRadius: BorderRadius.circular(2),
          ),
        );
      },
    );
  }
}

class _DoodleWallpaperPainter extends CustomPainter {
  static final List<_DoodlePoint> _points = _generateOrganicScatter();

  static List<_DoodlePoint> _generateOrganicScatter() {
    final list = <_DoodlePoint>[];
    final random = math.Random(1337);

    const int cols = 5;
    const int rows = 14;
    const double colW = 1.0 / cols;
    const double rowH = 1.0 / rows;

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final double jitterX = (random.nextDouble() - 0.5) * colW * 0.7;
        final double jitterY = (random.nextDouble() - 0.5) * rowH * 0.7;
        final double xRatio = (c + 0.5) * colW + jitterX;
        final double yRatio = (r + 0.5) * rowH + jitterY;
        final double rotation = (random.nextDouble() - 0.5) * 0.8;
        final double scale = 0.75 + random.nextDouble() * 0.5;
        final int type = random.nextInt(12);

        list.add(
          _DoodlePoint(
            xRatio: xRatio.clamp(0.05, 0.95),
            yRatio: yRatio.clamp(0.03, 0.97),
            rotation: rotation,
            scale: scale,
            type: type,
          ),
        );
      }
    }
    return list;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = const Color(0xFF95416C).withValues(alpha: 0.055)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;

    final fillPaint = Paint()
      ..color = const Color(0xFFFF6B35).withValues(alpha: 0.03)
      ..style = PaintingStyle.fill;

    for (final pt in _points) {
      final double drawX = pt.xRatio * size.width;
      final double drawY = pt.yRatio * size.height;

      canvas.save();
      canvas.translate(drawX, drawY);
      canvas.rotate(pt.rotation);
      canvas.scale(pt.scale);

      switch (pt.type) {
        case 0:
          _drawPaw(canvas, strokePaint, fillPaint);
          break;
        case 1:
          _drawCup(canvas, strokePaint);
          break;
        case 2:
          _drawMochiFace(canvas, strokePaint);
          break;
        case 3:
          _drawSparkle(canvas, strokePaint);
          break;
        case 4:
          _drawStickyNote(canvas, strokePaint);
          break;
        case 5:
          _drawHeart(canvas, strokePaint, fillPaint);
          break;
        case 6:
          _drawPaperPlane(canvas, strokePaint);
          break;
        case 7:
          _drawBobaCup(canvas, strokePaint);
          break;
        case 8:
          _drawClock(canvas, strokePaint);
          break;
        case 9:
          _drawEnvelope(canvas, strokePaint);
          break;
        case 10:
          _drawFish(canvas, strokePaint);
          break;
        case 11:
          _drawPlant(canvas, strokePaint, fillPaint);
          break;
      }

      canvas.restore();
    }
  }

  void _drawPaw(Canvas canvas, Paint stroke, Paint fill) {
    canvas.drawCircle(const Offset(0, 4), 5.5, fill);
    canvas.drawCircle(const Offset(0, 4), 5.5, stroke);
    canvas.drawCircle(const Offset(-5, -4), 2.2, stroke);
    canvas.drawCircle(const Offset(0, -7), 2.2, stroke);
    canvas.drawCircle(const Offset(5, -4), 2.2, stroke);
  }

  void _drawCup(Canvas canvas, Paint stroke) {
    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTRB(-6, -4, 6, 6),
      const Radius.circular(3),
    );
    canvas.drawRRect(rect, stroke);
    final handle = Path()
      ..moveTo(6, -2)
      ..arcToPoint(const Offset(6, 4), radius: const Radius.circular(4));
    canvas.drawPath(handle, stroke);
  }

  void _drawMochiFace(Canvas canvas, Paint stroke) {
    canvas.drawCircle(Offset.zero, 8, stroke);
    canvas.drawCircle(const Offset(-3, -2), 1, stroke);
    canvas.drawCircle(const Offset(3, -2), 1, stroke);
    final smile = Path()
      ..moveTo(-3, 2)
      ..quadraticBezierTo(0, 5, 3, 2);
    canvas.drawPath(smile, stroke);
  }

  void _drawSparkle(Canvas canvas, Paint stroke) {
    final path = Path()
      ..moveTo(0, -6)
      ..lineTo(0, 6)
      ..moveTo(-6, 0)
      ..lineTo(6, 0);
    canvas.drawPath(path, stroke);
  }

  void _drawStickyNote(Canvas canvas, Paint stroke) {
    final path = Path()
      ..moveTo(-6, -6)
      ..lineTo(6, -6)
      ..lineTo(6, 4)
      ..lineTo(3, 6)
      ..lineTo(-6, 6)
      ..close();
    canvas.drawPath(path, stroke);
  }

  void _drawHeart(Canvas canvas, Paint stroke, Paint fill) {
    final path = Path()
      ..moveTo(0, 5)
      ..cubicTo(-7, -2, -4, -6, 0, -3)
      ..cubicTo(4, -6, 7, -2, 0, 5);
    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);
  }

  void _drawPaperPlane(Canvas canvas, Paint stroke) {
    final path = Path()
      ..moveTo(-6, 4)
      ..lineTo(7, 0)
      ..lineTo(-6, -6)
      ..lineTo(-3, -1)
      ..close()
      ..moveTo(-3, -1)
      ..lineTo(7, 0);
    canvas.drawPath(path, stroke);
  }

  void _drawBobaCup(Canvas canvas, Paint stroke) {
    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTRB(-5, -6, 5, 6),
      const Radius.circular(2),
    );
    canvas.drawRRect(rect, stroke);
    // Straw
    canvas.drawLine(const Offset(0, -6), const Offset(2, -10), stroke);
  }

  void _drawClock(Canvas canvas, Paint stroke) {
    canvas.drawCircle(Offset.zero, 7, stroke);
    canvas.drawLine(Offset.zero, const Offset(0, -4), stroke);
    canvas.drawLine(Offset.zero, const Offset(3, 0), stroke);
  }

  void _drawEnvelope(Canvas canvas, Paint stroke) {
    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTRB(-7, -5, 7, 5),
      const Radius.circular(2),
    );
    canvas.drawRRect(rect, stroke);
    final flap = Path()
      ..moveTo(-7, -5)
      ..lineTo(0, 0)
      ..lineTo(7, -5);
    canvas.drawPath(flap, stroke);
  }

  void _drawFish(Canvas canvas, Paint stroke) {
    final path = Path()
      ..moveTo(-6, 0)
      ..quadraticBezierTo(0, -5, 5, 0)
      ..quadraticBezierTo(0, 5, -6, 0)
      ..lineTo(-9, -4)
      ..lineTo(-9, 4)
      ..close();
    canvas.drawPath(path, stroke);
  }

  void _drawPlant(Canvas canvas, Paint stroke, Paint fill) {
    // Pot
    final pot = Path()
      ..moveTo(-4, 2)
      ..lineTo(4, 2)
      ..lineTo(3, 7)
      ..lineTo(-3, 7)
      ..close();
    canvas.drawPath(pot, stroke);
    // Leaf arc
    final leaf = Path()
      ..moveTo(0, 2)
      ..quadraticBezierTo(-5, -3, -2, -7)
      ..quadraticBezierTo(2, -3, 0, 2);
    canvas.drawPath(leaf, stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BouncingDots extends StatefulWidget {
  const _BouncingDots();

  @override
  State<_BouncingDots> createState() => _BouncingDotsState();
}

class _BouncingDotsState extends State<_BouncingDots>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            final delay = index * 0.2;
            final double value =
                (math.sin(
                      (_controller.value * math.pi * 2) - (delay * math.pi),
                    ) +
                    1.0) /
                2.0;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              width: 5,
              height: 5,
              transform: Matrix4.translationValues(0, -value * 4, 0),
              decoration: const BoxDecoration(
                color: Color(0xFFFF6B35),
                shape: BoxShape.circle,
              ),
            );
          }),
        );
      },
    );
  }
}
