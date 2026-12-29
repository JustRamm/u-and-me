import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:audioplayers/audioplayers.dart';
import 'home_screen.dart';
import '../mochi/mochi_bot_screen.dart';
import '../chat/chat_list_screen.dart';
import '../profile/profile_screen.dart';
import '../chat/call_screen.dart';
import '../../widgets/custom_bottom_nav_bar.dart';
import '../../services/supabase_service.dart';
import '../../services/user_preferences_store.dart';
import '../../services/daily_quest_service.dart';
import '../../services/push_notification_service.dart';

class MainNavigationScreen extends StatefulWidget {
  /// Pass a specific tab index to override the persisted tab.
  /// Leave as -1 (default) to restore the last active tab from SharedPreferences.
  final int initialIndex;

  const MainNavigationScreen({super.key, this.initialIndex = -1});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  late int _currentIndex;
  final GlobalKey<AiWellnessBotScreenState> _mochiScreenKey = GlobalKey();
  RealtimeChannel? _callSubscription;
  RealtimeChannel? _messageSubscription;
  bool _showShiftRestoredBanner = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex >= 0 ? widget.initialIndex : 0;
    _checkShiftRestoredBanner();
    _listenForIncomingCalls();
    _listenForIncomingMessages();
    _checkIncompleteQuestNotification();
  }

  Future<void> _checkIncompleteQuestNotification() async {
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    final incompleteQuest =
        await DailyQuestService.instance.consumeIncompleteQuestForMochiNudge();
    if (incompleteQuest == null) return;

    final rawName = UserPreferencesStore.getUserName().trim();
    final firstName = rawName.isNotEmpty ? rawName.split(' ').first : 'bestie';

    await PushNotificationService.instance.showMochiNotification(
      title: 'Psst $firstName, quest check! 👀✨',
      body:
          'Your daily quest "$incompleteQuest" is still waiting on you—wanna knock it out real quick? 💪',
      payload: 'mochi_quest',
    );
  }

  void _listenForIncomingMessages() {
    _messageSubscription = SupabaseService.instance
        .subscribeToAllIncomingMessages(
          onNewMessage: (msgData) async {
            final senderName = (msgData['sender_name'] ?? 'Teammate').toString();
            if (await SupabaseService.instance.isUserBlocked(senderName) ||
                await SupabaseService.instance.isChatMuted(senderName)) {
              return;
            }
            final content = msgData['content'] ?? 'Sent you a message';
            final senderFirstName = senderName.split(' ').first;

            PushNotificationService.instance.showNotification(
              title: 'New Message from $senderFirstName',
              body: content.toString(),
              payload: 'chat_$senderName',
            );
          },
        );
  }

  /// Scenario 8: If user was clocked in before a force-kill, greet them
  /// with a subtle "Shift Restored" banner instead of losing their context.
  Future<void> _checkShiftRestoredBanner() async {
    final wasClockedIn = await UserPreferencesStore.isClockedIn();
    if (wasClockedIn && mounted) {
      setState(() => _showShiftRestoredBanner = true);
      // Auto-dismiss after 4 seconds
      Future.delayed(const Duration(seconds: 4), () {
        if (mounted) setState(() => _showShiftRestoredBanner = false);
      });
    }
  }

  void _listenForIncomingCalls() {
    _callSubscription = SupabaseService.instance.subscribeToIncomingCalls(
      onIncomingCall: (callData) async {
        if (!mounted) return;
        final callerName = (callData['caller_name'] ?? 'Teammate').toString();
        final isVideo = callData['is_video'] ?? true;
        final callId = callData['id']?.toString() ?? '';

        if (await SupabaseService.instance.isUserBlocked(callerName)) {
          if (callId.isNotEmpty) {
            SupabaseService.instance.updateCallStatus(
              callId: callId,
              status: 'rejected',
            );
          }
          return;
        }
        if (!mounted) return;

        String callerAvatar =
            (callData['caller_avatar'] ??
                    callData['avatar_url'] ??
                    callData['avatar'] ??
                    '')
                .toString();
        if (callerAvatar.isEmpty) {
          try {
            final teammates = await SupabaseService.instance
                .getCompanyTeammates();
            final match = teammates.firstWhere(
              (t) =>
                  (t['name'] as String? ?? '').trim().toLowerCase() ==
                  callerName.trim().toLowerCase(),
              orElse: () => {},
            );
            if (match.isNotEmpty) {
              callerAvatar =
                  (match['avatar_url'] as String? ??
                          match['avatar'] as String? ??
                          '')
                      .trim();
            }
          } catch (_) {}
        }

        // Show native phone system tray notification outside the app!
        if (callId.isNotEmpty) {
          PushNotificationService.instance.showCallNotification(
            callerName: callerName,
            isVideo: isVideo,
            callId: callId,
          );
        }

        final ringtonePlayer = AudioPlayer();
        try {
          ringtonePlayer.setReleaseMode(ReleaseMode.loop);
          ringtonePlayer.play(
            UrlSource(
              'https://assets.mixkit.co/active_storage/sfx/1359/1359-preview.mp3',
            ),
          );
        } catch (e) {
          debugPrint('Error playing incoming call ringtone: $e');
        }

        if (!mounted) return;

        showModalBottomSheet(
          context: context,
          isDismissible: false,
          enableDrag: false,
          backgroundColor: const Color(0xFFFAF8FF),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
          ),
          builder: (ctx) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top handle bar
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDEE1F8),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 20),

                // Caller Avatar DP with soft pulse ring
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(
                      color: isVideo
                          ? const Color(0xFFFF99C8)
                          : const Color(0xFFFF6B35),
                      width: 2.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color:
                            (isVideo
                                    ? const Color(0xFFFF99C8)
                                    : const Color(0xFFFF6B35))
                                .withValues(alpha: 0.2),
                        blurRadius: 16,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 40,
                    backgroundColor: const Color(0xFFFFDBD0),
                    child:
                        (callerAvatar.startsWith('http') ||
                            (callerAvatar.isNotEmpty &&
                                File(callerAvatar).existsSync()))
                        ? ClipOval(
                            child: callerAvatar.startsWith('http')
                                ? Image.network(
                                    callerAvatar,
                                    fit: BoxFit.cover,
                                    width: 80,
                                    height: 80,
                                    errorBuilder: (_, _, _) => Text(
                                      callerName.isNotEmpty
                                          ? callerName[0].toUpperCase()
                                          : '?',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 32,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFFAB3500),
                                      ),
                                    ),
                                  )
                                : Image.file(
                                    File(callerAvatar),
                                    fit: BoxFit.cover,
                                    width: 80,
                                    height: 80,
                                    errorBuilder: (_, _, _) => Text(
                                      callerName.isNotEmpty
                                          ? callerName[0].toUpperCase()
                                          : '?',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 32,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFFAB3500),
                                      ),
                                    ),
                                  ),
                          )
                        : Text(
                            callerName.isNotEmpty
                                ? callerName[0].toUpperCase()
                                : '?',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 32,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFFAB3500),
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 16),

                // Call type pill badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isVideo
                        ? const Color(0xFFFFF0F7)
                        : const Color(0xFFFFF0EB),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isVideo
                            ? Icons.videocam_rounded
                            : Icons.phone_in_talk_rounded,
                        color: isVideo
                            ? const Color(0xFF95416C)
                            : const Color(0xFFFF6B35),
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isVideo ? 'Incoming Video Call' : 'Incoming Voice Call',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isVideo
                              ? const Color(0xFF95416C)
                              : const Color(0xFFFF6B35),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Caller Name
                Text(
                  callerName,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF2D3142),
                  ),
                ),
                const SizedBox(height: 28),

                // Accept & Decline Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    GestureDetector(
                      onTap: () {
                        ringtonePlayer.stop();
                        ringtonePlayer.dispose();
                        if (callId.isNotEmpty) {
                          PushNotificationService.instance
                              .cancelCallNotification(callId);
                        }
                        SupabaseService.instance.updateCallStatus(
                          callId: callId,
                          status: 'rejected',
                        );
                        Navigator.pop(ctx);
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: const Color(0xFFDC2626),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFFDC2626,
                                  ).withValues(alpha: 0.3),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.call_end_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Decline',
                            style: GoogleFonts.plusJakartaSans(
                              color: const Color(0xFFDC2626),
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        ringtonePlayer.stop();
                        ringtonePlayer.dispose();
                        if (callId.isNotEmpty) {
                          PushNotificationService.instance
                              .cancelCallNotification(callId);
                        }
                        SupabaseService.instance.updateCallStatus(
                          callId: callId,
                          status: 'accepted',
                        );
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CallScreen(
                              teammate: {
                                'name': callerName,
                                'role': 'Teammate',
                                'avatar': callerAvatar,
                              },
                              isVideoCall: isVideo,
                              isIncoming: true,
                              callInviteData: callData,
                            ),
                          ),
                        );
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFF10B981,
                                  ).withValues(alpha: 0.3),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Icon(
                              isVideo
                                  ? Icons.videocam_rounded
                                  : Icons.call_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Accept',
                            style: GoogleFonts.plusJakartaSans(
                              color: const Color(0xFF10B981),
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    if (_callSubscription != null) {
      SupabaseService.instance.client.removeChannel(_callSubscription!);
    }
    if (_messageSubscription != null) {
      SupabaseService.instance.client.removeChannel(_messageSubscription!);
    }
    super.dispose();
  }

  late final List<Widget> _screens = [
    const HomeScreen(),
    MochiBotScreen(key: _mochiScreenKey),
    const ChatListScreen(),
    const ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF9F8),
      body: Stack(
        children: [
          IndexedStack(index: _currentIndex, children: _screens),

          // ── Scenario 8: Shift Restored Banner ─────────────────────────────
          if (_showShiftRestoredBanner)
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 16,
              right: 16,
              child: AnimatedOpacity(
                opacity: _showShiftRestoredBanner ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 350),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.restore_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Shift session restored from last session',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () =>
                              setState(() => _showShiftRestoredBanner = false),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white70,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: CustomBottomNavBar(
        selectedIndex: _currentIndex,
        onItemTapped: (index) {
          HapticFeedback.selectionClick();
          if (_currentIndex == 1 && index != 1) {
            _mochiScreenKey.currentState?.summarizeSessionIfNeeded();
          }
          if (_currentIndex != index) {
            setState(() {
              _currentIndex = index;
            });
            // Scenario 4: Immediately persist the newly selected tab
            UserPreferencesStore.setLastActiveTabIndex(index);
          }
        },
      ),
    );
  }
}
