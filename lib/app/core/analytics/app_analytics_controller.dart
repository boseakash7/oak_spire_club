import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import 'analytics_screens.dart';
import '../../modules/navigation/bottom_nav_controller.dart';

/// Central Firebase Analytics: `{screen}_view` and `{button}_click` events.
class AppAnalyticsController extends GetxController {
  AppAnalyticsController() : _analytics = FirebaseAnalytics.instance;

  final FirebaseAnalytics _analytics;

  static AppAnalyticsController get to => Get.find<AppAnalyticsController>();

  /// Runs [log] on the registered controller, fire-and-forget; does nothing
  /// before AppBinding has put it.
  static void track(Future<void> Function(AppAnalyticsController a) log) {
    if (!Get.isRegistered<AppAnalyticsController>()) return;
    unawaited(log(to));
  }

  /// Lowercase [a-z0-9_], max length so suffix `_view` / `_click` fits in 40 chars.
  static String sanitizeKey(String raw) {
    var s = raw.toLowerCase().trim().replaceAll(RegExp(r'[^a-z0-9_]+'), '_');
    s = s.replaceAll(RegExp(r'_+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
    if (s.isEmpty) return 'item';
    if (!RegExp(r'^[a-z]').hasMatch(s)) {
      s = 'k_$s';
    }
    const maxBase = 32;
    if (s.length > maxBase) {
      s = s.substring(0, maxBase).replaceAll(RegExp(r'_$'), '');
    }
    return s;
  }

  /// Logs custom event `{screenKey}_view` with `screen_name` parameter.
  Future<void> logScreenView(String screenKey) async {
    final base = sanitizeKey(screenKey);
    final name = '${base}_view';
    await _safeLog(name, {'screen_name': screenKey});
  }

  /// Logs custom event `{buttonKey}_click` with `button_name` and optional params.
  Future<void> logTap(String buttonKey, [Map<String, Object>? extra]) async {
    final base = sanitizeKey(buttonKey);
    final name = '${base}_click';
    final params = <String, Object>{'button_name': buttonKey};
    if (extra != null) {
      params.addAll(extra);
    }
    await _safeLog(name, params);
  }

  // --- Conversions ----------------------------------------------------------
  // Fixed GA4 names (no `_view` / `_click` suffix), so they can be marked as
  // key events in GA4 and imported into Google Ads as conversions. They fire
  // at the same moments as the matching Meta events (MetaAppEvents).

  /// GA4's recommended `sign_up`: an account was created.
  Future<void> logSignUp({String method = 'email'}) =>
      _safeLog('sign_up', {'method': method});

  /// GA4's recommended `begin_checkout`: a plan was confirmed and the payment
  /// sheet (Razorpay or the App Store) is opening.
  Future<void> logBeginCheckout({
    required String planId,
    double? value,
    required String currency,
  }) => _safeLog('begin_checkout', {
    'plan_id': planId,
    'currency': currency,
    'value': ?value,
  });

  /// Custom `trial_started`: Premium began with nothing charged yet. [method]
  /// is `store_trial` (a plan's free days) or `coupon` (a promo code, claimed
  /// in the app or on the website). A store trial carries the plan's price as
  /// `value`, which is what it renews at.
  Future<void> logTrialStarted({
    required String method,
    int? days,
    String? planId,
    String? coupon,
    String? source,
    double? value,
    String? currency,
  }) => _safeLog('trial_started', {
    'method': method,
    'days': ?days,
    'plan_id': ?planId,
    'coupon': ?coupon,
    'source': ?source,
    if (value != null && currency != null) ...{
      'value': value,
      'currency': currency,
    },
  });

  /// Custom `subscribe`: a paid plan with no free days was bought (a trial is
  /// [logTrialStarted] instead, as Meta's StartTrial / Subscribe split).
  Future<void> logSubscribe({
    required String planId,
    double? value,
    required String currency,
    required String transactionId,
  }) => _safeLog('subscribe', {
    'plan_id': planId,
    'currency': currency,
    'transaction_id': transactionId,
    'value': ?value,
  });

  /// When route is shell, log the active tab screen (not generic "shell").
  Future<void> logShellCurrentTab() async {
    if (!Get.isRegistered<BottomNavController>()) {
      await logScreenView(AnalyticsScreens.shellTabScreenName(0));
      return;
    }
    final idx = Get.find<BottomNavController>().index.value;
    await logScreenView(AnalyticsScreens.shellTabScreenName(idx));
  }

  Future<void> _safeLog(String name, Map<String, Object> params) async {
    if (kDebugMode) {
      debugPrint('[FirebaseAnalytics] → $name  $params');
    }
    try {
      await _analytics.logEvent(name: name, parameters: params);
    } catch (e, st) {
      debugPrint('[AppAnalytics] logEvent failed: $e');
      debugPrintStack(stackTrace: st);
    }
  }
}
