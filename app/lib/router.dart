import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/driver/payout_screen.dart';
import 'features/admin/commission_screen.dart';
import 'features/about/about_screen.dart';
import 'features/admin/admin_screens.dart';
import 'features/admin/settings_screen.dart';
import 'features/auth/code_screen.dart';
import 'features/auth/intro_screen.dart';
import 'features/wallet/wallet_screen.dart';
import 'features/about/legal_screen.dart';
import 'features/chat/chat_screen.dart';
import 'features/driver/become_driver_screen.dart';
import 'features/home/home_screen.dart';
import 'features/profile/person_screen.dart';
import 'features/profile/loading_screen.dart';
import 'features/profile/my_profile.dart';
import 'features/profile/profile_screen.dart';
import 'features/profile/welcome_screen.dart';
import 'features/rides/my_rides_screen.dart';
import 'features/rides/post_ride_screen.dart';
import 'features/notifications/notifications_screen.dart';
import 'features/rides/drive_screen.dart';
import 'features/trips/follow_trip_screen.dart';
import 'features/safety/reports_screen.dart';
import 'features/trips/find_ride_screen.dart';
import 'features/trips/my_trips_screen.dart';
import 'features/trips/ride_details_screen.dart';
import 'features/trips/ride_results_screen.dart';
import 'features/trips/trip_repository.dart';

/// All the app's screens and their addresses.
///
/// Where a user may go depends on two things:
///   signed out                    -> sign-in screens only
///   signed in, profile loading    -> loading screen
///   signed in, no first name or
///   phone number yet              -> welcome screen
///   signed in, has both           -> everything except sign-in and welcome
/// The router re-checks this whenever sign-in or the profile changes.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(signedInProvider, (_, _) => refresh.value++);
  ref.listen(myProfileProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final here = state.matchedLocation;
      final onSignIn = here.startsWith('/sign-in');
      // The privacy policy and terms open with or without an account.
      if (here.startsWith('/legal/')) return null;

      if (!ref.read(signedInProvider)) return onSignIn ? null : '/sign-in';

      // Right after sign-in the profile is still loading over the network, and
      // Riverpod keeps the signed-out value (no profile) until it arrives:
      // treat that as loading too, not as a profile.
      final me = ref.read(myProfileProvider).value;
      if (me == null) return here == '/loading' ? null : '/loading';

      if (!me.hasName || !me.hasPhone) return here == '/welcome' ? null : '/welcome';

      if (onSignIn || here == '/welcome' || here == '/loading') return '/';
      // Admin screens are for admins only (the database checks again).
      if (here.startsWith('/admin') && !me.isAdmin) return '/';
      return null; // stay where you are
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
      GoRoute(path: '/loading', builder: (context, state) => const LoadingScreen()),
      GoRoute(path: '/welcome', builder: (context, state) => const WelcomeScreen()),
      GoRoute(path: '/profile', builder: (context, state) => const ProfileScreen()),
      GoRoute(path: '/about', builder: (context, state) => const AboutScreen()),
      GoRoute(path: '/wallet', builder: (context, state) => const WalletScreen()),
      GoRoute(path: '/legal/privacy', builder: (context, state) => const LegalScreen(doc: LegalDoc.privacy)),
      GoRoute(path: '/legal/terms', builder: (context, state) => const LegalScreen(doc: LegalDoc.terms)),
      // Adding a phone or email to the account: the code sent to it.
      GoRoute(
        path: '/account/code',
        redirect: (context, state) => state.extra is String ? null : '/profile',
        builder: (context, state) => CodeScreen(to: state.extra! as String, addToAccount: true),
      ),
      GoRoute(
        path: '/person/:id',
        builder: (context, state) => PersonScreen(personId: state.pathParameters['id']!),
      ),
      GoRoute(path: '/driver/apply', builder: (context, state) => const BecomeDriverScreen()),
      GoRoute(path: '/rides', builder: (context, state) => const MyRidesScreen()),
      GoRoute(path: '/payout', builder: (context, state) => const PayoutScreen()),
      GoRoute(path: '/rides/new', builder: (context, state) => const PostRideScreen()),
      // With a RideSearch (from "Find this trip again"), the places and time come filled in.
      GoRoute(
        path: '/find',
        builder: (context, state) => FindRideScreen(initial: state.extra is RideSearch ? state.extra! as RideSearch : null),
      ),
      // Results and details need the search or ride they show; without it (e.g. after the app
      // restarts on that address) go back to "Where to?".
      GoRoute(
        path: '/find/results',
        redirect: (context, state) => state.extra is RideSearch ? null : '/find',
        builder: (context, state) => RideResultsScreen(search: state.extra! as RideSearch),
      ),
      GoRoute(
        path: '/find/ride',
        redirect: (context, state) => state.extra is RideMatch ? null : '/find',
        builder: (context, state) => RideDetailsScreen(match: state.extra! as RideMatch),
      ),
      GoRoute(path: '/trips', builder: (context, state) => const MyTripsScreen()),
      GoRoute(path: '/drive/:rideId', builder: (context, state) => DriveScreen(rideId: state.pathParameters['rideId']!)),
      GoRoute(
        path: '/follow/:rideId',
        builder: (context, state) => FollowTripScreen(rideId: state.pathParameters['rideId']!),
      ),
      // The chat's title ("Kicukiro → Kacyiru") comes with the address when known.
      GoRoute(
        path: '/chat/:rideId',
        builder: (context, state) =>
            ChatScreen(rideId: state.pathParameters['rideId']!, title: state.extra as String? ?? ''),
      ),
      GoRoute(path: '/admin/reports', builder: (context, state) => const ReportsScreen()),
      GoRoute(path: '/admin/commission', builder: (context, state) => const CommissionScreen()),
      GoRoute(
        path: '/admin/settings',
        builder: (context, state) => const SettingsScreen(),
        routes: [GoRoute(path: 'words', builder: (context, state) => const BlockedWordsScreen())],
      ),
      GoRoute(path: '/notifications', builder: (context, state) => const NotificationsScreen()),
      GoRoute(
        path: '/admin/drivers',
        builder: (context, state) => const ApplicationsScreen(),
        routes: [
          GoRoute(
            path: ':userId',
            builder: (context, state) => ApplicationScreen(userId: state.pathParameters['userId']!),
          ),
        ],
      ),
      GoRoute(
        path: '/sign-in',
        builder: (context, state) => const SignInStart(),
        routes: [
          GoRoute(
            path: 'code',
            // The phone number is passed from the phone screen. If it is
            // missing (for example after the app restarts), go back a step.
            redirect: (context, state) => state.extra is String ? null : '/sign-in',
            builder: (context, state) => CodeScreen(to: state.extra! as String),
          ),
        ],
      ),
    ],
  );
});
