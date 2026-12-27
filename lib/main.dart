import 'package:buddy/screens/details/service_details.dart';
import 'package:buddy/config/environment.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Import services for SystemChrome
import 'package:buddy/config/theme.dart';
import 'package:buddy/screens/home/home_page.dart';
import 'package:buddy/screens/details/property_details.dart';
import 'package:buddy/screens/profile/edit_profile.dart';
import 'package:buddy/screens/profile/my_listings.dart';
import 'package:buddy/screens/details/hostelpg_details.dart';
import 'package:buddy/screens/settings/privacy_page.dart';
// Edit pages removed: edit_hostelpg.dart, edit_property.dart, edit_service.dart
// Placeholder routes for removed edit pages (prevents build errors).
import 'package:buddy/screens/onboarding/flow/onboarding_flow.dart';
import 'package:buddy/screens/auth/phone_verification.dart'; // Added import for phone verification
import 'api/firebase_api.dart'; // Import Firebase API for notifications
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:buddy/screens/onboarding/splash_screen_wrapper.dart'; // Import the new splash screen wrapper
import 'package:buddy/screens/chat/chat_screen.dart'; // Import chat screen for notification navigation
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:buddy/screens/onboarding/landing_page_web.dart';
import 'services/performance_monitor_service.dart';
import 'services/notification_settings_service.dart';
import 'services/notification_handler_service.dart'; // NEW: Notification handler
import 'services/monetization_resolver.dart'; // NEW: Monetization resolver
import 'widgets/notification_permission_handler.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart'; // NEW: AdMob SDK

// Add RouteObserver
final RouteObserver<ModalRoute<void>> routeObserver =
    RouteObserver<ModalRoute<void>>();

// Background message handler
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: AppEnvironment.firebaseOptions);
  }
  debugPrint('Handling a background message: ${message.messageId}');
  // Message data logged only in debug mode
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Hide system navigation and status bars at app startup
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Outside the try below: a wrong environment must stop the app
  final firebaseOptions = AppEnvironment.firebaseOptions;

  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: firebaseOptions);
      debugPrint('Firebase initialized successfully');
    }

    // Initialize notification settings service
    final notificationService = NotificationSettingsService();
    await notificationService.init();
    debugPrint('Notification settings service initialized');

    // Initialize AdMob SDK (skip on web)
    if (!kIsWeb) {
      await MobileAds.instance.initialize();
      debugPrint('AdMob SDK initialized');
    }

    // Initialize monetization resolver
    final monetizationResolver = MonetizationResolver();
    await monetizationResolver.initialize();
    debugPrint('Monetization resolver initialized');

    // Set background message handler (skip on web)
    if (!kIsWeb) {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    }

    // Initialize notifications in the background to prevent blocking app startup
    _initializeNotificationsInBackground();

    // Initialize performance monitoring
    final performanceMonitor = PerformanceMonitorService();
    performanceMonitor.startPeriodicReporting();

    // Membership service initialization removed to prevent continuous reloading
  } catch (e) {
    debugPrint('Error initializing Firebase: $e');
    // Continue with app startup even if Firebase fails
  }

  runApp(const BuddyApp());
}

// Initialize notifications in background to prevent blocking app startup
void _initializeNotificationsInBackground() {
  Future.delayed(const Duration(milliseconds: 100), () async {
    try {
      // Skip on web platform
      if (kIsWeb) {
        debugPrint('Skipping notification initialization on web');
        return;
      }

      debugPrint('Starting background notification initialization...');
      final firebaseApi = FirebaseApi.instance;
      await firebaseApi.initNotifications();

      // Initialize notification handler service
      final notificationHandler = NotificationHandlerService();
      await notificationHandler.initialize();

      // Set up chat notification routing
      notificationHandler.onChatNotificationTap = (chatRoomId, senderId) {
        // Navigate to chat screen
        navigatorKey.currentState?.pushNamed(
          '/chat',
          arguments: {
            'otherUserId': senderId,
            'otherUserName': 'User', // Will be fetched in chat screen
          },
        );
      };

      debugPrint('Background notification initialization completed');
    } catch (e) {
      debugPrint('Error in background notification initialization: $e');
      // Don't block app startup - notifications will be disabled
    }
  });
}

class BuddyApp extends StatelessWidget {
  const BuddyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Livora',
      theme: BuddyTheme.lightTheme,
      darkTheme: BuddyTheme.darkTheme,
      themeMode: ThemeMode.system,
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey, // Use global navigator key
      navigatorObservers: [routeObserver], // Add route observer
      // Screens without an app bar still need readable status bar icons
      builder:
          (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value:
                Theme.of(context).brightness == Brightness.dark
                    ? SystemUiOverlayStyle.light
                    : SystemUiOverlayStyle.dark,
            child: child!,
          ),
      home: NotificationPermissionHandler(child: AuthStateHandler()),
      routes: {
        '/auth-options': (context) => const OnboardingEntry(skipWelcome: true),
        '/phone-verification':
            (context) =>
                PhoneVerificationPage(), // Added route for phone verification
        '/home': (context) => const HomeScreen(),
        '/editProfile': (context) => const EditProfilePage(),
        '/myListings': (context) => const MyListingsPage(),
        '/chat': (context) {
          final args =
              ModalRoute.of(context)?.settings.arguments
                  as Map<String, dynamic>?;
          if (args == null) {
            return const Scaffold(
              body: Center(child: Text('Invalid chat data')),
            );
          }
          return ChatScreen(
            otherUserId: args['otherUserId'] as String,
            otherUserName: args['otherUserName'] as String,
          );
        },
        '/hostelpg_details': (context) {
          final args =
              ModalRoute.of(context)?.settings.arguments
                  as Map<String, dynamic>?;
          final hostelId = args?['hostelId'] as String? ?? '';
          return HostelDetailsScreen(propertyId: hostelId);
        },
        '/propertyDetails': (context) {
          final args =
              ModalRoute.of(context)?.settings.arguments
                  as Map<String, dynamic>?;
          final propertyId = args?['propertyId'] as String? ?? '';
          return PropertyDetailsScreen(propertyId: propertyId);
        },
        '/service_details': (context) {
          final args =
              ModalRoute.of(context)?.settings.arguments
                  as Map<String, dynamic>?;
          final serviceId = args?['serviceId'] as String? ?? '';
          return ServiceDetailsScreen(serviceId: serviceId);
        },
        // Edit routes removed: `/editProperty`, `/editHostelPG`, `/editService`
        // '/flatmateDetails': (context) => const FlatmateDetailsPage(),
        '/privacyPolicy': (context) => const PrivacyPolicyPage(),
      },
    );
  }
}

class AuthStateHandler extends StatelessWidget {
  const AuthStateHandler({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        } else if (snapshot.hasData) {
          return const SplashScreenWrapper();
        } else {
          // Show LandingPageWeb for web, OnboardingScreenWrapper for others
          if (kIsWeb) {
            return const LivoraLandingPage();
          } else {
            return const OnboardingEntry();
          }
        }
      },
    );
  }
}
