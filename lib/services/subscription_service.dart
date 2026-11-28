import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/client.dart';
import '../models/json_helpers.dart';

class FeatureAccessResult {
  final String feature;
  final bool hasAccess;
  final String? reason;
  final String? reasonEn;
  final String tier;
  final int remainingToday;
  final int? limitPerDay;
  final DateTime? resetsAt;
  final String? upgradeTo;

  FeatureAccessResult({
    required this.feature,
    required this.hasAccess,
    this.reason,
    this.reasonEn,
    required this.tier,
    this.remainingToday = 0,
    this.limitPerDay,
    this.resetsAt,
    this.upgradeTo,
  });

  factory FeatureAccessResult.fromJson(Map<String, dynamic> json) =>
      FeatureAccessResult(
        feature: parseString(json['feature']) ?? '',
        hasAccess: parseBool(json['has_access']) ?? false,
        reason: parseString(json['reason']),
        reasonEn: parseString(json['reason_en']),
        tier: parseString(json['tier']) ?? 'free',
        remainingToday: parseInt(json['remaining_today']) ?? 0,
        limitPerDay: parseInt(json['limit_per_day']),
        resetsAt: json['resets_at'] != null
            ? DateTime.tryParse(json['resets_at'].toString())
            : null,
        upgradeTo: parseString(json['upgrade_to']),
      );
}

class SubscriptionStatus {
  final String tier;
  final bool isTrial;
  final bool isActive;
  final DateTime? expiresAt;
  final DateTime? trialEndsAt;
  final String? paymentProvider;
  final Map<String, int> usageToday;
  final Map<String, int?> limits;
  final int maxWatchlist;
  final int maxPortfolio;
  final int maxDailyAiAnalysis;

  SubscriptionStatus({
    required this.tier,
    this.isTrial = false,
    this.isActive = true,
    this.expiresAt,
    this.trialEndsAt,
    this.paymentProvider,
    this.usageToday = const {},
    this.limits = const {},
    this.maxWatchlist = 3,
    this.maxPortfolio = 3,
    this.maxDailyAiAnalysis = 2,
  });

  bool get isAdmin => tier == 'admin' || tier == 'superadmin' || tier == 'owner';
  bool get isPlus => tier == 'plus' || isPremium;
  bool get isPremium =>
      tier == 'premium' ||
      tier == 'pro' ||
      tier == 'vip_pass' ||
      tier.startsWith('b2b_') ||
      isAdmin ||
      isTrial;
  bool get isFree => !isPlus && !isPremium;

  bool hasFeature(String feature) {
    if (isPremium || isAdmin || isTrial) return true;
    switch (feature) {
      case 'ai_analysis':
        if (isPlus) return true;
        return (usageToday['ai_analysis'] ?? 0) < maxDailyAiAnalysis;
      case 'backtesting':
      case 'ai_learning':
      case 'portfolio_analysis':
        return isPlus || isPremium;
      case 'recommendations':
        return isPlus || isPremium;
      case 'predictions':
        return isPremium;
      case 'reports_export':
        return isPremium;
      case 'portfolio_unlimited':
        return isPlus || isPremium;
      case 'watchlist_unlimited':
        return isPlus || isPremium;
      // ── Fix 8: 7 new paywall gates (Task 27-A audit §5/6/7/8 +
      // PAYWALL-STRATEGY-FINAL §5.2 — must mirror upgrade_modal.dart cases) ──
      // Gate 2: Exit Radar — Pro feature, Plus-tier minimum (sell-timing
      //   insight, not a safety feature per Rule 50).
      case 'exit_radar':
        return isPlus || isPremium;
      // Gate 1: fair_value — Pro feature, Plus-tier minimum.
      case 'fair_value':
        return isPlus || isPremium;
      // Gate 6: screener_depth — deeper-than-top-3 screener results.
      case 'screener_depth':
        return isPlus || isPremium;
      // Gate 3: accuracy_details — accuracy breakdown per persona/signal.
      case 'accuracy_details':
        return isPremium;
      // Gate 4: historical_trades — trade history.
      case 'historical_trades':
        return isPremium;
      // Gate 5: advanced_lessons — premium academy content.
      case 'advanced_lessons':
        return isPremium;
      // Gate 7: predictions_tickers — ticker list inside predictions.
      case 'predictions_tickers':
        return isPremium;
      default:
        return true;
    }
  }

  int remainingToday(String feature) {
    if (isPlus || isPremium || isAdmin || isTrial) return -1;
    switch (feature) {
      case 'ai_analysis':
        return (maxDailyAiAnalysis - (usageToday['ai_analysis'] ?? 0))
            .clamp(0, maxDailyAiAnalysis);
      default:
        return 0;
    }
  }

factory SubscriptionStatus.fromJson(Map<String, dynamic> json) {
    final rawSub = json['subscription'];
    final Map<String, dynamic> sub = (rawSub is Map)
        ? Map<String, dynamic>.from(rawSub)
        : json;

    final rawUsage = json['usage_today'];
    final Map<String, dynamic> usage = (rawUsage is Map)
        ? Map<String, dynamic>.from(rawUsage)
        : {};

    final rawLimits = json['limits'];
    final Map<String, dynamic> limitMap = (rawLimits is Map)
        ? Map<String, dynamic>.from(rawLimits)
        : {};

    // Parse tier from multiple possible locations (backend sends 'tier', 'plan_name', 'plan_id')
    final String rawTier = (sub['tier'] ?? sub['plan_name'] ?? sub['plan_id'] ?? json['tier'] ?? 'free').toString().toLowerCase();

    // Parse isTrial STRICTLY - never default to true!
    // Backend sends is_in_trial inside subscription or trial object
    final bool isTrialActive = parseBool(sub['is_in_trial'])
        ?? parseBool(json['trial']?['is_in_trial'])
        ?? parseBool(sub['is_trial'])
        ?? false;

    // Parse maxWatchlist/maxPortfolio from plan object or limits with FREE defaults (3), not 999
    final int maxWatchlist = parseInt(sub['plan']?['max_watchlist'])
        ?? parseInt(limitMap['max_watchlist_items'])
        ?? (rawTier == 'free' ? 3 : 999);

    final int maxPortfolio = parseInt(sub['plan']?['max_portfolio'])
        ?? parseInt(limitMap['max_portfolio_items'])
        ?? (rawTier == 'free' ? 3 : 999);

    final int maxDailyAiAnalysis = parseInt(limitMap['max_ai_analysis_per_day'])
        ?? (rawTier == 'free' ? 2 : 999);

    return SubscriptionStatus(
      tier: rawTier,
      isTrial: isTrialActive,
      isActive: (sub['status'] ?? 'active') == 'active' ||
          (sub['status'] ?? 'active') == 'trialing',
      expiresAt: sub['expires_at'] != null
          ? DateTime.tryParse(sub['expires_at'].toString())
          : null,
      trialEndsAt: sub['trial_ends_at'] != null
          ? DateTime.tryParse(sub['trial_ends_at'].toString())
          : null,
      paymentProvider: parseString(sub['payment_provider']),
      usageToday: usage.map((k, v) => MapEntry(k, parseInt(v) ?? 0)),
      limits: limitMap.map((k, v) => MapEntry(k, parseInt(v))),
      maxWatchlist: maxWatchlist,
      maxPortfolio: maxPortfolio,
      maxDailyAiAnalysis: maxDailyAiAnalysis,
    );
  }

  Map<String, dynamic> toJson() => {
        'tier': tier,
        'is_trial': isTrial,
        'is_active': isActive,
        'expires_at': expiresAt?.toIso8601String(),
        'max_watchlist': maxWatchlist,
        'max_portfolio': maxPortfolio,
        'max_daily_ai_analysis': maxDailyAiAnalysis,
      };
}

class SubscriptionService {
  SubscriptionService._();
  static final SubscriptionService instance = SubscriptionService._();

  SubscriptionStatus? _currentStatus;
  DateTime? _lastFetch;
  static const _ttl = Duration(minutes: 5);
  static const _cacheKey = 'subscription_status';

  SubscriptionStatus? get currentStatus => _currentStatus;
  String get tier => _currentStatus?.tier ?? 'free';
  bool get isPlus => _currentStatus?.isPlus ?? false;
  bool get isPremium => _currentStatus?.isPremium ?? false;
  bool get isFree => _currentStatus?.isFree ?? true;

  Future<void> init() async {
    await _loadFromCache();
  }

  Future<void> _loadFromCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(_cacheKey);
      if (cached != null) {
        _currentStatus = SubscriptionStatus.fromJson(jsonDecode(cached));
        _lastFetch = DateTime.now();
      }
    } catch (_) {}
  }

  Future<void> _saveToCache() async {
    if (_currentStatus == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(_currentStatus!.toJson()));
    } catch (_) {}
  }

  Future<SubscriptionStatus> getStatus({bool forceRefresh = false}) async {
    if (!forceRefresh &&
        _currentStatus != null &&
        _lastFetch != null &&
        DateTime.now().difference(_lastFetch!) < _ttl) {
      return _currentStatus!;
    }

    try {
      final user = await api.getUser();
      final response = await api.getCurrentSubscription();
      _currentStatus = SubscriptionStatus.fromJson(response);
      if (user?.isAdmin == true) {
        _currentStatus = SubscriptionStatus(
          tier: 'admin',
          isTrial: false,
          isActive: true,
          maxWatchlist: 999,
          maxPortfolio: 999,
          maxDailyAiAnalysis: 999,
        );
      }
      _lastFetch = DateTime.now();
      await _saveToCache();
    } catch (e) {
      debugPrint('[Subscription] Failed to fetch status: $e');
      final user = await api.getUser();
      if (user?.isAdmin == true) {
        _currentStatus = SubscriptionStatus(
          tier: 'admin',
          isTrial: false,
          isActive: true,
          maxWatchlist: 999,
          maxPortfolio: 999,
          maxDailyAiAnalysis: 999,
        );
      } else {
        _currentStatus ??= SubscriptionStatus(tier: 'free', isTrial: false);
      }
    }
    return _currentStatus!;
  }

  Future<SubscriptionStatus> refresh() => getStatus(forceRefresh: true);

  Future<FeatureAccessResult> checkAccess(String feature) async {
    try {
      final response = await api.dio.post(
        '/api/subscription/check-access',
        data: {'feature': feature},
      );
      return FeatureAccessResult.fromJson(response.data);
    } catch (e) {
      debugPrint('[Subscription] check-access failed: $e');
      await getStatus(forceRefresh: false);
      final has = _currentStatus?.hasFeature(feature) ?? false;
      return FeatureAccessResult(
        feature: feature,
        hasAccess: has,
        tier: _currentStatus?.tier ?? 'free',
        remainingToday: _currentStatus?.remainingToday(feature) ?? 0,
      );
    }
  }

  bool hasAccess(String feature) =>
      _currentStatus?.hasFeature(feature) ?? false;

  bool canAddToWatchlist(int currentCount) {
    if (isPlus || isPremium) return true;
    final max = _currentStatus?.maxWatchlist ?? 3;
    return currentCount < max;
  }

  bool canAddToPortfolio(int currentCount) {
    if (isPlus || isPremium) return true;
    final max = _currentStatus?.maxPortfolio ?? 3;
    return currentCount < max;
  }

  Future<void> clearCache() async {
    _currentStatus = null;
    _lastFetch = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_cacheKey);
    } catch (_) {}
  }
}
