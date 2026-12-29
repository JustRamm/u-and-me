import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:camera/camera.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/mochi_prompt_service.dart';
import 'services/supabase_service.dart';
import 'services/user_preferences_store.dart';
import 'services/session_manager_service.dart';
import 'services/offline_sync_service.dart';
import 'services/sign_out_flag.dart';
import 'services/biometric_lock_service.dart';
import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'screens/error/global_crash_screen.dart';
import 'screens/error/no_connectivity_screen.dart';
import 'screens/auth/auth_screen.dart';
import 'theme/app_theme.dart';
import 'router/app_router.dart';

List<CameraDescription> availableDeviceCameras = [];

/// Global navigator key — now shared with GoRouter in router/app_router.dart.

// Scenario 6: markUserInitiatedSignOut() and userInitiatedSignOut flag
// are now located in services/sign_out_flag.dart.

late final Future<void> appInitFuture;

Future<void> _initializeApp() async {
  try {
    await dotenv.load(fileName: ".env");
  } catch (_) {}

  await Future.wait([
    SupabaseService.instance.init().catchError((e) {
      debugPrint('Supabase init error: $e');
    }),
    UserPreferencesStore.loadProfileData().catchError((e) {
      debugPrint('UserPrefs load error: $e');
    }),
  ]);

  // Non-blocking background hardware & prompt initialization
  availableCameras().then((cameras) {
    availableDeviceCameras = cameras;
  }).catchError((e) {
    debugPrint('Camera async initialization info: $e');
  });

  MochiPromptService.instance.ensureLoaded().catchError((_) {});

  // Initialize Background Session & Sync Managers
  SessionManagerService.instance.initialize();
  OfflineSyncService.instance.initialize();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Kick off initialization asynchronously in background
  appInitFuture = _initializeApp();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );

  // Intercept known Flutter Web engine browser window resize assertion errors
  FlutterError.onError = (FlutterErrorDetails details) {
    final msg = details.exceptionAsString();
    if (msg.contains('ViewInsets') || msg.contains('isNonNegative')) {
      return;
    }
    Sentry.captureException(details.exception, stackTrace: details.stack);
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    final msg = error.toString();
    if (msg.contains('ViewInsets') || msg.contains('isNonNegative')) {
      return true; // Suppress web engine window resize calculation assertion
    }
    Sentry.captureException(error, stackTrace: stack);
    return false;
  };

  // Global Crash Catcher boundary
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return GlobalCrashScreen(errorDetails: details);
  };

  String sentryDsn = '';
  try {
    await dotenv.load(fileName: '.env');
    sentryDsn = dotenv.env['SENTRY_DSN']?.trim() ?? '';
  } catch (_) {}

  if (sentryDsn.isNotEmpty) {
    await SentryFlutter.init(
      (options) {
        options.dsn = sentryDsn;
        options.tracesSampleRate = 0.2;
      },
      appRunner: () => runApp(const ProviderScope(child: UAndMeApp())),
    );
  } else {
    // Mount Flutter app UI immediately when SENTRY_DSN is not configured yet
    runApp(const ProviderScope(child: UAndMeApp()));
  }
}

class UAndMeApp extends StatefulWidget {
  const UAndMeApp({super.key});

  @override
  State<UAndMeApp> createState() => _UAndMeAppState();
}

class _UAndMeAppState extends State<UAndMeApp> {
  late StreamSubscription<List<ConnectivityResult>> _connectivitySubscription;
  StreamSubscription<AuthState>? _authSubscription;
  bool _isOffline = false;

  @override
  void initState() {
    super.initState();
    BiometricLockService.instance.checkAndLockOnStartup();

    // ── Connectivity Listener ─────────────────────────────────────────────
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen(
      (List<ConnectivityResult> results) {
        final isOffline = results.isEmpty || results.contains(ConnectivityResult.none);
        if (isOffline != _isOffline) {
          setState(() => _isOffline = isOffline);
        }
      },
    );

    // ── Scenarios 7 & 9: Global Auth State Listener ───────────────────────
    // Listens for JWT expiry, remote session revocation, and admin bans.
    // Fires silently for the full app lifetime — no polling required.
    if (SupabaseService.instance.isInitialized) {
      try {
        _authSubscription = SupabaseService.instance.client.auth.onAuthStateChange.listen(
          (AuthState authState) async {
            final event = authState.event;
            debugPrint('[UAndMeApp] onAuthStateChange: $event');

            switch (event) {
              case AuthChangeEvent.signedOut:
                if (userInitiatedSignOut) {
                  userInitiatedSignOut = false;
                  return;
                }
                await UserPreferencesStore.setIsLoggedIn(false);
                final nav = appNavigatorKey.currentState;
                if (nav != null) {
                  nav.pushAndRemoveUntil(
                    MaterialPageRoute(
                      builder: (_) => const AuthScreen(initialIsLogin: true),
                    ),
                    (route) => false,
                  );
                }
                break;

              case AuthChangeEvent.tokenRefreshed:
              case AuthChangeEvent.signedIn:
                await UserPreferencesStore.setIsLoggedIn(true);
                break;

              default:
                break;
            }
          },
          onError: (Object error) {
            debugPrint('[UAndMeApp] Auth stream error: $error');
          },
        );
      } catch (e) {
        debugPrint('[UAndMeApp] Could not subscribe to Auth state: $e');
      }
    }
  }

  @override
  void dispose() {
    _connectivitySubscription.cancel();
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'U & ME',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      routerConfig: appRouter,
      builder: (context, child) {
        return Stack(
          children: [
            child ?? const SizedBox.shrink(),
            // ── Scenario 13: Offline banner (overlay, never blocks routing) ─
            if (_isOffline)
              Positioned(
                top: MediaQuery.of(context).padding.top + 8,
                left: 16,
                right: 16,
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDC2626).withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.15),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.wifi_off_rounded, color: Colors.white, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Offline Mode — Cache is Active',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => NoConnectivityScreen(
                                  onReconnected: () {
                                    setState(() => _isOffline = false);
                                  },
                                ),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Details',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            // ── Biometric / Phone Lock Session Gate ──────────────────────
            ValueListenableBuilder<bool>(
              valueListenable: BiometricLockService.instance.isLocked,
              builder: (context, isLocked, _) {
                if (!isLocked) return const SizedBox.shrink();
                return Positioned.fill(
                  child: Material(
                    color: const Color(0xFFFAF8FF),
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 84,
                              height: 84,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEEE8FF),
                                borderRadius: BorderRadius.circular(28),
                              ),
                              child: const Icon(
                                Icons.fingerprint_rounded,
                                size: 46,
                                color: Color(0xFF6C4CE0),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'U & ME is Locked',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.titleDark,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ValueListenableBuilder<String?>(
                              valueListenable: BiometricLockService.instance.lockMessage,
                              builder: (context, msg, _) {
                                return Text(
                                  msg ??
                                      'Use your phone’s fingerprint, face, or screen lock to continue.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.beVietnamPro(
                                    fontSize: 14,
                                    height: 1.5,
                                    color: AppTheme.onSurfaceVariant,
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 28),
                            SizedBox(
                              width: double.infinity,
                              height: 52,
                              child: ElevatedButton.icon(
                                onPressed: () =>
                                    BiometricLockService.instance.authenticate(),
                                icon: const Icon(Icons.lock_open_rounded),
                                label: Text(
                                  'Unlock with Phone Biometric',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(26),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: () async {
                                markUserInitiatedSignOut();
                                await UserPreferencesStore.logout();
                                BiometricLockService.instance.unlockAfterSignOut();
                                final nav = appNavigatorKey.currentState;
                                if (nav != null) {
                                  nav.pushAndRemoveUntil(
                                    MaterialPageRoute(
                                      builder: (_) => const AuthScreen(initialIsLogin: true),
                                    ),
                                    (route) => false,
                                  );
                                }
                              },
                              child: Text(
                                'Sign Out',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFFDC2626),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
