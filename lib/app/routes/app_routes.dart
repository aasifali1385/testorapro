part of 'app_pages.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const home = '/home';
  static const game = '/game/:id';
  static const wallet = '/wallet';
  static const profile = '/profile';
  static const plans = '/plans';
  static const payment = '/plans/pay/:id';
  static const refer = '/refer';

  /// Invite links: `/invite?ref=CODE`.
  static const invite = '/invite';

  /// e.g. `/plans/pay/gold`.
  static String payFor(String planId) => '/plans/pay/$planId';

  /// e.g. `/game/dragon-keep`.
  static String gameDetails(String id) => '/game/$id';
}
