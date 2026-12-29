import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../screens/auth/onboarding_wrapper_screen.dart';
import '../screens/chat/direct_chat_screen.dart';
import '../screens/main/main_navigation_screen.dart';
import '../screens/system/notifications_screen.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

final GoRouter appRouter = GoRouter(
  navigatorKey: appNavigatorKey,
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const OnboardingWrapperScreen(),
    ),
    GoRoute(
      path: '/home',
      builder: (context, state) => const MainNavigationScreen(initialIndex: 0),
    ),
    GoRoute(
      path: '/mochi',
      builder: (context, state) => const MainNavigationScreen(initialIndex: 2),
    ),
    GoRoute(
      path: '/notifications',
      builder: (context, state) => const NotificationsScreen(),
    ),
    GoRoute(
      path: '/chat/:name',
      builder: (context, state) {
        final name = Uri.decodeComponent(
          state.pathParameters['name'] ?? 'Teammate',
        );
        return DirectChatScreen(
          teammate: {'name': name, 'role': 'Teammate', 'avatar': ''},
        );
      },
    ),
  ],
);
