// lib/core/router/app_router.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/auth/auth_screen.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/auth/reset_password_screen.dart';
import '../../features/auth/splash_screen.dart';
import '../../features/bookings/booking_flow_screen.dart';
import '../../features/bookings/bookings_screen.dart';
import '../../features/catalog/book_detail_screen.dart';
import '../../features/catalog/search_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/loans/loans_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/recommendations/recommendations_screen.dart';
import 'app_shell.dart';

// Keyed on status, not loggedIn: unknown -> unauthenticated doesn't change
// loggedIn (false both ways), but it has to move the user off the splash.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Ref ref) {
    ref.listen(authControllerProvider.select((s) => s.status), (prev, next) {
      if (prev != next) notifyListeners();
    });
  }
}

// A tab is not pushed over the last one: the shell fades the new tab in
// (`AppShell`), so the page has no transition of its own and the old tab is gone
// at once. Without this the theme's page transition would keep the old tab
// mounted under the new one for its 350 ms. Each tab is still its own page, so
// every visit builds a fresh screen.
GoRoute _tab(String path, Widget screen) => GoRoute(
      path: path,
      pageBuilder: (context, state) => NoTransitionPage<void>(key: state.pageKey, child: screen),
    );

/// Pages reached with no session, or while it is still being checked, or in a
/// browser that is logged in: someone who forgot their password has no session,
/// and a link from an email opens wherever it is clicked. `redirect` leaves them
/// alone when the router lands on one by `go` or a deep link. A PUSHED route is
/// judged again by the location underneath it (on a refresh, and on the browser's
/// Back), so `/reset-password` must always be reached by `go` or a link, never
/// pushed.
const kOpenRoutes = {'/forgot-password', '/reset-password'};

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh(ref);
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    // Runs on the very first frame -- before the session check can finish --
    // which is why there's an `unknown` state at all.
    redirect: (context, state) {
      final status = ref.read(authControllerProvider).status;
      final location = state.matchedLocation;
      if (kOpenRoutes.contains(location)) return null;
      if (status == AuthStatus.unknown) return location == '/splash' ? null : '/splash';
      if (status == AuthStatus.unauthenticated) return location == '/login' ? null : '/login';
      return (location == '/login' || location == '/splash') ? '/home' : null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/login', builder: (context, state) => const AuthScreen()),
      // The login screen passes the email it holds in `extra`; it never goes in the URL.
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) =>
            ForgotPasswordScreen(initialEmail: state.extra is String ? state.extra as String : ''),
      ),
      // The emailed link: `${APP_URL}/#/reset-password?token=<raw>`. The token goes
      // to the screen exactly as the address has it. Keyed on it: another link
      // opened in the same tab keeps this route's page key (the query is not
      // part of it), so without the key the screen would keep the old link's
      // typed passwords, or its refused view.
      GoRoute(
        path: '/reset-password',
        builder: (context, state) {
          final token = state.uri.queryParameters['token'];
          return ResetPasswordScreen(key: ValueKey(token), token: token);
        },
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(location: state.matchedLocation, child: child),
        routes: [
          _tab('/home', const HomeScreen()),
          _tab('/search', const SearchScreen()),
          _tab('/loans', const LoansScreen()),
          _tab('/bookings', const BookingsScreen()),
          _tab('/profile', const ProfileScreen()),
        ],
      ),
      GoRoute(path: '/book/:id', builder: (context, state) => BookDetailScreen(bookId: state.pathParameters['id']!)),
      GoRoute(path: '/booking/new', builder: (context, state) => const BookingFlowScreen()),
      GoRoute(path: '/recommendations', builder: (context, state) => const RecommendationsScreen()),
    ],
  );
});
