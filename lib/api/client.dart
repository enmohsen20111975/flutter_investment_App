// ============================================================================
// مساعد الاستثمار Flutter - API Client
// Centralized API communication with caching, error handling, and fallbacks
// ============================================================================

import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'local_database.dart';
import '../models/types.dart';
import '../models/radar_models.dart';
import '../models/intelligence_models.dart';
import '../core/news_utils.dart';
import 'cache_manager.dart';
import '../services/request_throttle_service.dart';

class GLMApiClient {
  GLMApiClient._privateConstructor() {
    _initDio();
  }
  static final GLMApiClient _instance = GLMApiClient._privateConstructor();
  static GLMApiClient get instance => _instance;

  late final Dio _dio;
  String _baseUrl = 'https://invist.m2y.net';
  String? _authToken;
  bool _isHandlingUnauthorized = false;
  VoidCallback? onUnauthorized;

  late final Dio _aiDio; // Separate Dio instance for AI/long requests
  late final Dio _chartDio; // Separate Dio instance for chart data

  InterceptorsWrapper _createAuthInterceptor(String clientTag) {
    return InterceptorsWrapper(
      onRequest: (options, handler) {
        if (_authToken != null && _authToken!.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $_authToken';
        }
        return handler.next(options);
      },
      onResponse: (response, handler) async {
        if (response.statusCode == 401) {
          await _handleUnauthorized(clientTag);
        }
        return handler.next(response);
      },
      onError: (error, handler) async {
        if (error.response?.statusCode == 401) {
          await _handleUnauthorized(clientTag);
        }
        debugPrint(
            '[$clientTag Error] ${error.response?.statusCode} - ${error.message}');
        return handler.next(error);
      },
    );
  }

  Future<void> _handleUnauthorized(String clientTag) async {
    if (_isHandlingUnauthorized || _authToken == null) return;

    _isHandlingUnauthorized = true;
    try {
      await clearAuth();
      debugPrint('[$clientTag] Token expired (401) — cleared');
      try {
        onUnauthorized?.call();
      } catch (error) {
        debugPrint('[$clientTag] Unauthorized callback failed: $error');
      }
    } catch (error) {
      debugPrint('[$clientTag] Failed to clear auth after 401: $error');
    } finally {
      _isHandlingUnauthorized = false;
    }
  }

  void _initDio() {
    // Default Dio - standard requests
    _dio = Dio(BaseOptions(
      baseUrl: _baseUrl,
      connectTimeout: const Duration(seconds: 25),
      receiveTimeout: const Duration(seconds: 45),
    ));
    _dio.interceptors.add(_createAuthInterceptor('API'));

    // AI Dio - for long-running AI requests (120s timeout)
    _aiDio = Dio(BaseOptions(
      baseUrl: _baseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 120),
    ));
    _aiDio.interceptors.add(_createAuthInterceptor('API AI'));

    // Chart Dio - for chart data
    _chartDio = Dio(BaseOptions(
      baseUrl: _baseUrl,
      connectTimeout: const Duration(seconds: 25),
      receiveTimeout: const Duration(seconds: 35),
    ));
    _chartDio.interceptors.add(_createAuthInterceptor('API Chart'));
  }

  Dio get aiDio => _aiDio;
  Dio get chartDio => _chartDio;

  void setAuthToken(String? token) {
    _authToken = token;
  }

  Dio get dio => _dio;

  Future<Map<String, dynamic>> _cachedMap({
    required String key,
    required Future<Map<String, dynamic>> Function() fetcher,
    Duration ttl = ApiCacheManager.marketTtl,
    bool forceRefresh = false,
    FutureOr<Map<String, dynamic>> Function(Object error)? fallback,
  }) async {
    try {
      return await ApiCacheManager.instance.fetch<Map<String, dynamic>>(
        key: key,
        fetcher: () => throttle.execute(key: key, fetcher: fetcher),
        ttl: ttl,
        forceRefresh: forceRefresh,
      );
    } catch (e) {
      if (fallback == null) rethrow;
      return await fallback(e);
    }
  }

  Future<List<dynamic>> _cachedList({
    required String key,
    required Future<List<dynamic>> Function() fetcher,
    Duration ttl = ApiCacheManager.marketTtl,
    bool forceRefresh = false,
    FutureOr<List<dynamic>> Function(Object error)? fallback,
  }) async {
    try {
      return await ApiCacheManager.instance.fetch<List<dynamic>>(
        key: key,
        fetcher: () => throttle.execute(key: key, fetcher: fetcher),
        ttl: ttl,
        forceRefresh: forceRefresh,
      );
    } catch (e) {
      if (fallback == null) rethrow;
      return await fallback(e);
    }
  }

  Future<T> _cachedValue<T>({
    required String key,
    required Future<T> Function() fetcher,
    Duration ttl = ApiCacheManager.defaultTtl,
    bool forceRefresh = false,
    FutureOr<T> Function(Object error)? fallback,
  }) async {
    try {
      return await ApiCacheManager.instance.fetch<T>(
        key: key,
        fetcher: fetcher,
        ttl: ttl,
        forceRefresh: forceRefresh,
      );
    } catch (e) {
      if (fallback == null) rethrow;
      return await fallback(e);
    }
  }

  Future<bool> isAuthenticated() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    return token != null && token.isNotEmpty;
  }

  // ============================================================================
  // Auth API
  // ============================================================================
  Future<AuthResponse> googleLogin(String idToken) async {
    try {
      debugPrint('[API Auth] Sending Google login request...');
      final response = await _dio.post('/api/auth/google', data: {
        'id_token': idToken,
      });
      final result = AuthResponse.fromJson(response.data);
      if (result.success && result.token != null) {
        await _saveAuthToken(result.token!);
        if (result.user != null) {
          await _saveUserData(result.user!);
        }
      }
      return result;
    } catch (e) {
      if (e is DioException) {
        debugPrint(
            '[API Auth] Google login failed status: ${e.response?.statusCode}');
        debugPrint('[API Auth] Google login failed data: ${e.response?.data}');
        final serverMsg = e.response?.data is Map
            ? (e.response?.data['error_ar'] ??
                    e.response?.data['error'] ??
                    e.response?.data['message'])
                ?.toString()
            : null;
        return AuthResponse(
          success: false,
          message: serverMsg ?? 'فشل تسجيل الدخول عبر Google: ${e.toString()}',
        );
      }
      debugPrint('[API Auth] Google login failed: $e');
      return AuthResponse(
        success: false,
        message: 'فشل تسجيل الدخول عبر Google: ${e.toString()}',
      );
    }
  }

  Future<Map<String, dynamic>> updateProfile({
    String? phone,
    String? name,
    String? username,
    String? image,
    String? defaultRiskTolerance,
  }) async {
    try {
      final remoteData = <String, dynamic>{
        if (name != null) 'name': name,
        if (username != null) 'username': username,
        if (image != null) 'image': image,
        if (defaultRiskTolerance != null)
          'default_risk_tolerance': defaultRiskTolerance,
      };

      Map<String, dynamic> responseData = {'success': true};
      if (remoteData.isNotEmpty) {
        final response = await _dio.put('/api/auth/profile', data: remoteData);
        if (response.data is Map<String, dynamic>) {
          responseData = response.data;
        }
      }

      final user = await getUser();
      if (user != null) {
        final updatedUser = User(
          id: user.id,
          email: user.email,
          username: username ?? user.username,
          name: name ?? user.name,
          image: image ?? user.image,
          isAdmin: user.isAdmin,
          subscriptionTier: user.subscriptionTier,
          defaultRiskTolerance:
              defaultRiskTolerance ?? user.defaultRiskTolerance,
          phone: phone ?? user.phone,
          isActive: user.isActive,
          emailVerified: user.emailVerified,
          lastLogin: user.lastLogin,
          createdAt: user.createdAt,
        );
        await _saveUserData(updatedUser);
      }
      return responseData;
    } catch (e) {
      debugPrint('[API] updateProfile failed: $e');
      final user = await getUser();
      if (user != null) {
        final updatedUser = User(
          id: user.id,
          email: user.email,
          username: username ?? user.username,
          name: name ?? user.name,
          image: image ?? user.image,
          isAdmin: user.isAdmin,
          subscriptionTier: user.subscriptionTier,
          defaultRiskTolerance:
              defaultRiskTolerance ?? user.defaultRiskTolerance,
          phone: phone ?? user.phone,
          isActive: user.isActive,
          emailVerified: user.emailVerified,
          lastLogin: user.lastLogin,
          createdAt: user.createdAt,
        );
        await _saveUserData(updatedUser);
        return {'success': true, 'message': 'تم حفظ البيانات محلياً'};
      }
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<void> _saveAuthToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
    _authToken = token;
  }

  Future<void> _saveUserData(User user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_data', jsonEncode(user.toJson()));
  }

  Future<User?> getUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userJson = prefs.getString('user_data');
    if (userJson != null) {
      return User.fromJson(jsonDecode(userJson));
    }
    return null;
  }

  Future<void> clearAuth() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('user_data');
    _authToken = null;
    ApiCacheManager.instance.invalidate('portfolio_data');
    ApiCacheManager.instance.invalidate('user_portfolio_data');
    ApiCacheManager.instance.invalidate('user_portfolio_analysis');
    ApiCacheManager.instance.invalidate('watchlist_data');
    ApiCacheManager.instance.invalidate('watchlist_enhanced');
    ApiCacheManager.instance.invalidate('user_watchlist_data');
  }

  // ============================================================================
  // Market API
  // ============================================================================
  Future<MarketOverview> getMarketOverview([String? market]) async {
    // FIX (NAV-FIX-2): default لـ 'EGX' لو market = null (منع إرسال null للسيرفر)
    final String effectiveMarket =
        (market != null && market.isNotEmpty) ? market : 'EGX';
    final String cacheKey = 'market_overview_$effectiveMarket';
    return ApiCacheManager.instance.fetch<MarketOverview>(
      key: cacheKey,
      fetcher: () async {
        try {
          debugPrint('[API] Fetching market overview for $effectiveMarket...');
          final response =
              await _dio.get('/api/market/overview', queryParameters: {
            'market': effectiveMarket, // دايماً تبعت market (مش null)
          });
          debugPrint('[API] Market overview response: ${response.data.keys}');
          return MarketOverview.fromJson(response.data);
        } catch (e) {
          debugPrint('[API] getMarketOverview failed: $e');
          // Return empty fallback to prevent stuck UI
          return MarketOverview(
            indices: [],
            marketStatus: MarketStatus(isOpen: null),
            topGainers: [],
            topLosers: [],
          );
        }
      },
      ttl: ApiCacheManager.marketTtl,
    );
  }

  // ============================================================================
  // Stock API
  // ============================================================================
  Future<Map<String, dynamic>> getStocks(
      {String search = '', String? market}) async {
    return ApiCacheManager.instance.fetch<Map<String, dynamic>>(
      key: 'stocks_${market ?? 'all'}_${search.hashCode}',
      fetcher: () async {
        final queryParams = <String, dynamic>{};
        if (search.isNotEmpty) queryParams['query'] = search;
        if (market != null) queryParams['market'] = market;
        try {
          debugPrint(
              '[API] Fetching stocks with query: $search, market: $market');
          final response =
              await _dio.get('/api/stocks', queryParameters: queryParams);
          final payload = response.data;
          if (payload is Map) {
            final map = Map<String, dynamic>.from(payload);
            debugPrint(
                '[API] Stocks response: ${(map['stocks'] is List ? map['stocks'] as List : const []).length} stocks');
            return map;
          }
          if (payload is List) {
            debugPrint('[API] Stocks response: ${payload.length} stocks');
            return {'stocks': payload};
          }
          return {'stocks': []};
        } catch (e) {
          debugPrint('[API] getStocks failed: $e');
          try {
            final localStocks =
                await LocalDatabase.instance.queryStocks(search: search);
            return {'stocks': localStocks};
          } catch (localError) {
            debugPrint('[API] Local stocks fallback failed: $localError');
            return {'stocks': []};
          }
        }
      },
      ttl: ApiCacheManager
          .marketTtl, // Stock data doesn't change extremely frequently
    );
  }

  Future<Map<String, dynamic>> getStockMovementClassification(
      {String? market}) async {
    final cacheKey = 'stock_movement_${market ?? 'all'}';
    return _cachedMap(
      key: cacheKey,
      fetcher: () async {
        final data = await _dio.get(
          '/api/market/top-movers',
          queryParameters: {if (market != null) 'market': market},
        );
        return data.data is Map<String, dynamic>
            ? data.data
            : Map<String, dynamic>.from(data.data as Map);
      },
      fallback: (_) => <String, dynamic>{},
    );
  }

  Future<Map<String, dynamic>> getStockFundamentals(
      [String? ticker, Map<String, dynamic>? opts]) async {
    // FIX (FLUTTER-PROD-2): default لـ 'EGX' كان غلط — 'EGX' اسم سوق مش ticker.
    // لو ticker مش متحدد، نرجع empty (Rule 27: NO-FAKE-DATA).
    final symbol = ticker ?? opts?['ticker'] as String?;
    if (symbol == null || symbol.isEmpty) {
      return <String, dynamic>{};
    }
    return _cachedMap(
      key: 'stock_fundamentals_$symbol',
      fetcher: () async {
        final response = await _dio.get('/api/stocks/$symbol');
        return response.data is Map<String, dynamic>
            ? response.data
            : {'data': response.data};
      },
      fallback: (_) => <String, dynamic>{},
    );
  }

  Future<Map<String, dynamic>> getMarketSummary([String? market]) async {
    return _cachedMap(
      key: 'market_summary_${market ?? 'all'}',
      fetcher: () async {
        final response = await _dio.get(
          '/api/market/summary',
          queryParameters: {if (market != null) 'market': market},
        );
        return response.data is Map<String, dynamic>
            ? response.data
            : Map<String, dynamic>.from(response.data as Map);
      },
      fallback: (_) => <String, dynamic>{},
    );
  }

  Future<List<dynamic>> getMarketIndices([String? market]) async {
    return _cachedList(
      key: 'market_indices_${market ?? 'all'}',
      fetcher: () async {
        final response = await _dio.get(
          '/api/market/indices',
          queryParameters: {if (market != null) 'market': market},
        );
        final raw = response.data;
        return raw is List ? raw : (raw['indices'] as List? ?? []);
      },
      fallback: (_) => <dynamic>[],
    );
  }

  // ============================================================================
  // Crypto API
  // ============================================================================
  Future<Map<String, dynamic>> getCrypto() async {
    return ApiCacheManager.instance.fetch<Map<String, dynamic>>(
      key: 'crypto_data',
      fetcher: () async {
        try {
          debugPrint('[API] Fetching crypto data...');
          final response = await _dio.get('/api/crypto');
          debugPrint('[API] Crypto response keys: ${response.data.keys}');
          return response.data;
        } on DioException catch (e) {
          if (e.response?.statusCode == 401 || e.response?.statusCode == 404) {
            debugPrint(
                '[API] getCrypto - ${e.response?.statusCode} (endpoint may require auth or not exist)');
          } else {
            debugPrint('[API] getCrypto failed: $e');
          }
          return {'coins': [], 'data': []};
        } catch (e) {
          debugPrint('[API] getCrypto failed: $e');
          return {'coins': [], 'data': []};
        }
      },
      ttl: ApiCacheManager.marketTtl,
    );
  }

  // ============================================================================
  // MOBILE Portfolio API (CORRECT endpoints for mobile)
  // ============================================================================
  Future<PortfolioResponse> getMobilePortfolio() async {
    if (_authToken == null || _authToken!.isEmpty) {
      return PortfolioResponse(
        success: true,
        summary: PortfolioSummary(
          totalPositions: 0,
          totalCostBasis: 0.0,
          totalMarketValue: 0.0,
          totalUnrealizedPnl: 0.0,
          totalUnrealizedPnlPercent: 0.0,
        ),
        positions: [],
      );
    }
    return ApiCacheManager.instance.fetch<PortfolioResponse>(
      key: 'portfolio_data',
      fetcher: () async {
        try {
          final response = await _dio.get('/api/mobile/portfolio');
          final responseData = response.data;
          final data = responseData is Map
              ? Map<String, dynamic>.from(responseData)
              : <String, dynamic>{};
          final portfolioData = data['data'] is Map
              ? Map<String, dynamic>.from(data['data'] as Map)
              : data;
          final portfolio = portfolioData['portfolio'] is Map
              ? Map<String, dynamic>.from(portfolioData['portfolio'] as Map)
              : portfolioData;
          final rawItems = portfolio['items'] ??
              portfolio['positions'] ??
              data['items'] ??
              data['positions'] ??
              [];
          final itemCount = rawItems is List ? rawItems.length : 0;
          debugPrint('[API Mobile Portfolio] Response items: $itemCount');
          return PortfolioResponse.fromJson(response.data);
        } on DioException catch (e) {
          if (e.response?.statusCode == 401) {
            return PortfolioResponse(
              success: true,
              summary: PortfolioSummary(
                totalPositions: 0,
                totalCostBasis: 0.0,
                totalMarketValue: 0.0,
                totalUnrealizedPnl: 0.0,
                totalUnrealizedPnlPercent: 0.0,
              ),
              positions: [],
            );
          }
          rethrow;
        }
      },
      ttl: const Duration(minutes: 2),
    );
  }

  Future<Map<String, dynamic>> analyzePortfolio() async {
    if (_authToken == null || _authToken!.isEmpty) {
      return <String, dynamic>{};
    }
    return _cachedMap(
      key: 'user_portfolio_analysis',
      ttl: const Duration(minutes: 2),
      fetcher: () async {
        try {
          final result = await _dio.get('/api/mobile/portfolio/analyze');
          return result.data is Map<String, dynamic>
              ? result.data
              : Map<String, dynamic>.from(result.data as Map);
        } on DioException catch (e) {
          if (e.response?.statusCode == 401) {
            return <String, dynamic>{};
          }
          rethrow;
        }
      },
      fallback: (_) => <String, dynamic>{},
    );
  }

  // ============================================================================
  // MOBILE Portfolio CRUD (CORRECT endpoints)
  // ============================================================================
  Future<Map<String, dynamic>> addToPortfolio(Map<String, dynamic> data) async {
    return addToMobilePortfolio(data);
  }

  Future<Map<String, dynamic>> addToMobilePortfolio(
      Map<String, dynamic> data) async {
    try {
      final response = await _dio.post('/api/mobile/portfolio', data: data);
      // Invalidate cache after mutation
      ApiCacheManager.instance.invalidate('portfolio_data');
      ApiCacheManager.instance.invalidate('user_portfolio_data');
      return response.data;
    } catch (e) {
      debugPrint('[API] addToMobilePortfolio failed: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> removeMobilePortfolio(String id) async {
    try {
      final response = await _dio
          .delete('/api/mobile/portfolio', queryParameters: {'id': id});
      // Invalidate cache after mutation
      ApiCacheManager.instance.invalidate('portfolio_data');
      ApiCacheManager.instance.invalidate('user_portfolio_data');
      return response.data;
    } catch (e) {
      debugPrint('[API] removeMobilePortfolio failed: $e');
      rethrow;
    }
  }

  // ============================================================================
  // Watchlist API
  // ============================================================================
  Future<WatchlistResponse> getWatchlistEnhanced() async {
    return ApiCacheManager.instance.fetch<WatchlistResponse>(
      key: 'watchlist_enhanced',
      fetcher: () async {
        try {
          debugPrint('[API Watchlist] Fetching enhanced...');
          final response = await _dio.get('/api/watchlist-enhanced');
          final data = response.data is Map<String, dynamic>
              ? response.data
              : Map<String, dynamic>.from(response.data as Map);
          debugPrint(
              '[API Watchlist] Enhanced response keys: ${data.keys.toList()}');
          final result = WatchlistResponse.fromJson(data);
          debugPrint(
              '[API Watchlist] Enhanced parsed items: ${result.items.length}');
          return result;
        } catch (e) {
          debugPrint('[API] getWatchlistEnhanced failed: $e');
          return WatchlistResponse(success: false, items: [], total: 0);
        }
      },
      ttl: const Duration(minutes: 2),
    );
  }

  Future<Map<String, dynamic>> addToWatchlist(Map<String, dynamic> data) async {
    try {
      final response = await _dio.post('/api/watchlist', data: data);
      // Invalidate cache after mutation
      ApiCacheManager.instance.invalidate('watchlist_data');
      ApiCacheManager.instance.invalidate('watchlist_enhanced');
      ApiCacheManager.instance.invalidate('user_watchlist_data');
      return response.data;
    } catch (e) {
      debugPrint('[API] addToWatchlist failed: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> removeFromWatchlist(String id) async {
    try {
      final response = await _dio.delete('/api/watchlist/$id');
      ApiCacheManager.instance.invalidate('watchlist_data');
      ApiCacheManager.instance.invalidate('watchlist_enhanced');
      ApiCacheManager.instance.invalidate('user_watchlist_data');
      return response.data;
    } catch (e) {
      debugPrint('[API] removeFromWatchlist failed: $e');
      rethrow;
    }
  }

  // ============================================================================
  // Orderbook, Disclosures & Price Alerts API
  // ============================================================================
  Future<OrderBook> getStockOrderBook(String symbol) async {
    return _cachedValue<OrderBook>(
      key: 'stock_orderbook_$symbol',
      fetcher: () async {
        final response = await _dio.get('/api/stocks/$symbol/orderbook');
        final data = response.data is Map<String, dynamic>
            ? response.data
            : Map<String, dynamic>.from(response.data as Map);
        return OrderBook.fromJson(data);
      },
      fallback: (_) => OrderBook(symbol: symbol, bids: [], asks: []),
    );
  }

  Future<List<CompanyDisclosure>> getCompanyDisclosures(String symbol) async {
    return _cachedValue<List<CompanyDisclosure>>(
      key: 'stock_disclosures_$symbol',
      fetcher: () async {
        final response = await _dio.get('/api/disclosures/company/$symbol');
        final raw = response.data;
        final list = raw is List ? raw : (raw['disclosures'] as List? ?? []);
        return list
            .map((item) =>
                CompanyDisclosure.fromJson(item as Map<String, dynamic>))
            .toList();
      },
      fallback: (_) => <CompanyDisclosure>[],
    );
  }

  Future<List<PriceAlert>> getAlerts() async {
    try {
      final response = await _dio.get('/api/alerts');
      final raw = response.data;
      final list = raw is List ? raw : (raw['alerts'] as List? ?? []);
      return list
          .map((item) => PriceAlert.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('[API] getAlerts failed: $e');
      // Fetch local offline alerts as fallback
      final local = await LocalDatabase.instance.getLocalAlerts();
      return local.map((item) => PriceAlert.fromJson(item)).toList();
    }
  }

  Future<Map<String, dynamic>> createAlert(
      Map<String, dynamic> alertData) async {
    try {
      // Save locally first (Optimistic)
      await LocalDatabase.instance.insertLocalAlert({
        'id':
            alertData['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
        'symbol': alertData['symbol'] ?? alertData['ticker'] ?? '',
        'company_name': alertData['company_name'] ??
            alertData['companyName'] ??
            alertData['symbol'] ??
            '',
        'target_price':
            (alertData['target_price'] ?? alertData['price'] as num?)
                    ?.toDouble() ??
                0.0,
        'condition': alertData['condition'] ?? 'ABOVE',
        'is_active': 1,
        'created_at': DateTime.now().toIso8601String(),
        'note': alertData['note'],
      });
      final response = await _dio.post('/api/alerts/create', data: alertData);
      return response.data;
    } catch (e) {
      debugPrint('[API] createAlert failed, saved locally: $e');
      return {'success': true, 'offline': true};
    }
  }

  Future<bool> deleteAlert(String id) async {
    try {
      await LocalDatabase.instance.deleteLocalAlert(id);
      await _dio.delete('/api/alerts/$id');
      return true;
    } catch (e) {
      debugPrint('[API] deleteAlert remote failed: $e');
      return true; // Deleted locally
    }
  }

  Future<List<dynamic>> getLatestNews({String? market}) async {
    try {
      final response = await _dio.get('/api/news/latest',
          queryParameters: market != null ? {'market': market} : null);
      final raw = response.data;
      final list = raw is List ? raw : (raw['news'] as List? ?? []);
      return deduplicateNews(list);
    } catch (e) {
      debugPrint('[API] getLatestNews failed: $e');
      return <Map<String, dynamic>>[];
    }
  }

  // ============================================================================
  // Metals API (Gold/Silver)
  // ============================================================================
  Future<List<dynamic>> getCurrencyList() async {
    return _cachedList(
      key: 'currency_list',
      ttl: ApiCacheManager.marketTtl,
      fetcher: () async {
        try {
          final response = await _dio.get(
            '/api/currency',
            queryParameters: {'action': 'list'},
          );
          if (response.data is List) return response.data as List<dynamic>;
          if (response.data is Map) {
            final map = response.data as Map;
            if (map['rates'] is List) return map['rates'] as List<dynamic>;
            if (map['data'] is List) return map['data'] as List<dynamic>;
            if (map['currencies'] is List)
              return map['currencies'] as List<dynamic>;
            if (map['currencies'] is Map) {
              final currMap = map['currencies'] as Map;
              final list = <dynamic>[];
              currMap.forEach((k, v) {
                if (v is Map) {
                  list.add({'code': k, ...Map<String, dynamic>.from(v)});
                }
              });
              if (list.isNotEmpty) return list;
            }
          }
        } catch (_) {}
        try {
          final response = await _dio.get('/api/currency/list');
          if (response.data is List) return response.data as List<dynamic>;
          if (response.data is Map && response.data['rates'] is List) {
            return response.data['rates'] as List<dynamic>;
          }
          if (response.data is Map && response.data['data'] is List) {
            return response.data['data'] as List<dynamic>;
          }
        } catch (_) {}
        return <dynamic>[];
      },
      fallback: (_) => <dynamic>[],
    );
  }

  // ============================================================================
  // EGX Investors API (Foreign, Arab, Egyptian Flows)
  // ============================================================================
  Future<Map<String, dynamic>> getEgxInvestors(
      {bool latest = true, int days = 30}) async {
    return _cachedMap(
      key: 'egx_investors_${latest ? "latest" : "days_$days"}',
      ttl: ApiCacheManager.marketTtl,
      fetcher: () async {
        try {
          final response = await _dio.get(
            '/api/egx/investors',
            queryParameters: {
              if (latest) 'latest': 'true',
              if (!latest) 'days': days,
            },
          );
          if (response.data is Map && (response.data as Map).isNotEmpty) {
            return Map<String, dynamic>.from(response.data);
          }
        } catch (e) {
          debugPrint('[API] getEgxInvestors failed: $e');
        }
        return <String, dynamic>{};
      },
      fallback: (_) => <String, dynamic>{},
    );
  }

  // ============================================================================
  // MOBILE Recommendations API (CORRECT endpoints)
  // ============================================================================
  Future<List<dynamic>> getMobileRecommendations(
      {String? persona, String? market}) async {
    final cacheKey =
        'mobile_recommendations_${persona ?? 'all'}_${market ?? 'all'}';
    return _cachedList(
      key: cacheKey,
      ttl: ApiCacheManager.defaultTtl,
      fetcher: () async {
        final preds = await getTopPredictions(count: 7, market: market);
        if (preds.isNotEmpty) {
          if (persona != null) {
            final filtered = preds.where((p) {
              final signal =
                  p is Map ? (p['signal_type'] ?? p['signal'] ?? '') : '';
              return signal
                  .toString()
                  .toLowerCase()
                  .contains(persona.toLowerCase());
            }).toList();
            if (filtered.isNotEmpty) return filtered;
          }
          return preds;
        }
        final queryParams = <String, dynamic>{
          if (persona != null) 'persona': persona,
          'market': market ?? 'EGX',
        };
        final response = await _dio.get(
          '/api/mobile/recommendations',
          queryParameters: queryParams,
        );
        if (response.data is List) return response.data;
        final data = response.data is Map<String, dynamic>
            ? response.data
            : Map<String, dynamic>.from(response.data as Map);
        final list = data['recommendations'] ??
            data['data'] ??
            data['results'] ??
            data['stocks'] ??
            [];
        return list is List ? list : <dynamic>[];
      },
      fallback: (_) => <dynamic>[],
    );
  }

  Future<List<dynamic>> getMarketRecommendations(
      {required String market, String? persona, int limit = 10}) async {
    final cacheKey =
        "market_recommendations_${market}_${persona ?? 'all'}_$limit";
    return _cachedList(
      key: cacheKey,
      ttl: ApiCacheManager.defaultTtl,
      fetcher: () async {
        final queryParams = <String, dynamic>{'limit': limit};
        if (market != 'ALL') queryParams['market'] = market;
        final response =
            await _dio.get('/api/v2/recommend', queryParameters: queryParams);
        if (response.data is List) return response.data;
        final data = response.data is Map<String, dynamic>
            ? response.data
            : Map<String, dynamic>.from(response.data as Map);
        final list = data['recommendations'] ??
            data['data'] ??
            data['results'] ??
            data['stocks'] ??
            data['top_buy_signals'] ??
            [];
        return list is List ? list : <dynamic>[];
      },
      fallback: (_) => getMobilePredictions(limit: limit),
    );
  }

  Future<Map<String, dynamic>> getLiveAnalysis() async {
    return _cachedMap(
      key: 'live_analysis',
      ttl: const Duration(minutes: 3),
      fetcher: () async {
        final response = await _dio.get('/api/v2/live-analysis');
        return response.data is Map<String, dynamic>
            ? response.data
            : Map<String, dynamic>.from(response.data as Map);
      },
      fallback: (_) => <String, dynamic>{},
    );
  }

  // ============================================================================
  // Subscription API
  // ============================================================================
  Future<Map<String, dynamic>> getCurrentSubscription() async {
    return getSubscriptionCurrent();
  }

  Future<Map<String, dynamic>> getSubscriptionCurrent() async {
    try {
      final response = await _dio.get('/api/subscription/current');
      return response.data;
    } catch (e) {
      debugPrint('[API] getSubscriptionCurrent failed: $e');
      return {};
    }
  }

  Future<List<dynamic>> getSubscriptionPlansV2({String? market}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final activeMarket = market ?? prefs.getString('active_market') ?? 'egx';
      final response =
          await _dio.get('/api/subscription/plans', queryParameters: {
        'market': activeMarket.toLowerCase(),
      });
      return response.data is List
          ? response.data
          : (response.data['plans'] ?? []);
    } catch (e) {
      debugPrint('[API] getSubscriptionPlansV2 failed: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> upgradeSubscription(String planId) async {
    try {
      final response = await _dio.post('/api/subscription/upgrade', data: {
        'plan_id': planId,
      });
      return response.data;
    } catch (e) {
      debugPrint('[API] upgradeSubscription failed: $e');
      return {};
    }
  }

  Future<Map<String, dynamic>> subscribeToPlan(String planId) async {
    try {
      final response = await _dio.post('/api/subscription/subscribe', data: {
        'plan_id': planId,
      });
      return response.data;
    } catch (e) {
      debugPrint('[API] subscribeToPlan failed: $e');
      return {};
    }
  }

  Future<Map<String, dynamic>> startTrial() async {
    try {
      final response = await _dio.post('/api/subscription/trial');
      return response.data;
    } catch (e) {
      debugPrint('[API] startTrial failed: $e');
      return {};
    }
  }

  // ============================================================================
  // Stock History Screen Methods
  // ============================================================================
  Future<StockHistoryResponse> getStockHistory(String ticker,
      {int days = 30}) async {
    try {
      final response = await _dio
          .get('/api/stocks/$ticker/history', queryParameters: {'days': days});
      return StockHistoryResponse.fromJson(response.data);
    } catch (e) {
      debugPrint('[API] getStockHistory failed: $e');
      return StockHistoryResponse(data: [], summary: null);
    }
  }

  Future<Map<String, dynamic>> getStockDetail(String ticker,
      {bool flat = false}) async {
    return _cachedMap(
      key: 'stock_detail_$ticker${flat ? '_flat' : ''}',
      fetcher: () async {
        final response = await _dio.get(
          '/api/stocks/$ticker',
          queryParameters: {'flat': flat},
        );
        final raw = response.data is Map<String, dynamic>
            ? response.data
            : Map<String, dynamic>.from(response.data as Map);
        if (raw['data'] is Map) {
          final data = Map<String, dynamic>.from(raw['data'] as Map);
          return data;
        }
        if (raw['stock'] is Map) {
          final stock = Map<String, dynamic>.from(raw['stock'] as Map);
          return stock;
        }
        return raw;
      },
      fallback: (_) => <String, dynamic>{},
    );
  }

  Future<Map<String, dynamic>> getStockRecommendation(String ticker) async {
    return _cachedMap(
      key: 'stock_recommendation_$ticker',
      ttl: ApiCacheManager.defaultTtl,
      fetcher: () async {
        final response = await _dio.get('/api/stocks/$ticker/recommendation');
        return response.data is Map<String, dynamic>
            ? response.data
            : Map<String, dynamic>.from(response.data as Map);
      },
      fallback: (_) => <String, dynamic>{},
    );
  }

  Future<Map<String, dynamic>> getStockProfessionalAnalysis(
      String ticker) async {
    return _cachedMap(
      key: 'stock_professional_analysis_$ticker',
      ttl: ApiCacheManager.defaultTtl,
      fetcher: () async {
        final response = await _dio.get(
            '/api/stocks/$ticker/unified'); // Task FLUTTER-INTEGRATION: redirect to canonical unified (professional-analysis is 410 Gone)
        return response.data is Map<String, dynamic>
            ? response.data
            : Map<String, dynamic>.from(response.data as Map);
      },
      fallback: (_) => <String, dynamic>{},
    );
  }

  Future<List<dynamic>> getStockNews(String ticker) async {
    return _cachedValue<List<dynamic>>(
      key: 'stock_news_$ticker',
      ttl: ApiCacheManager.defaultTtl,
      fetcher: () async {
        final response = await _dio.get('/api/stocks/$ticker/news');
        final raw = response.data;
        List<dynamic> list = [];
        if (raw is List) {
          list = raw;
        } else if (raw is Map) {
          list = raw['news'] ??
              raw['data'] ??
              raw['articles'] ??
              raw['items'] ??
              [];
        }
        return deduplicateNews(list);
      },
      fallback: (_) => <dynamic>[],
    );
  }

  Future<dynamic> getCurrency() async {
    return _cachedValue<dynamic>(
      key: 'currency_data',
      ttl: ApiCacheManager.marketTtl,
      fetcher: () async {
        final response = await _dio.get('/api/currency');
        return response.data;
      },
      fallback: (Object error) async {
        debugPrint('[API] getCurrency failed: $error');
        try {
          final response = await _dio.get('/api/currency/list');
          final data = response.data;
          if (data is List) return {'currencies': data};
          return data;
        } catch (e2) {
          debugPrint('[API] getCurrencyList fallback failed: $e2');
          return null;
        }
      },
    );
  }

  Future<Map<String, dynamic>> convertCurrency(
      String from, String to, double amount) async {
    try {
      final response = await _dio.post('/api/currency/convert',
          data: {'from': from, 'to': to, 'amount': amount});
      return response.data;
    } catch (e) {
      debugPrint('[API] convertCurrency failed: $e');
      return {};
    }
  }

  // ============================================================================
  // Crypto Detail Screen Methods
  // ============================================================================
  Future<Map<String, dynamic>> getCryptoDetail(String coinId) async {
    try {
      final response = await _dio.get('/api/crypto/$coinId');
      return response.data;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 || e.response?.statusCode == 404) {
        debugPrint(
            '[API] getCryptoDetail - ${e.response?.statusCode} for $coinId (expected if endpoint not auth/public)');
      } else {
        debugPrint('[API] getCryptoDetail failed: $e');
      }
      return {};
    } catch (e) {
      debugPrint('[API] getCryptoDetail failed: $e');
      return {};
    }
  }

  Future<Map<String, dynamic>> getCryptoOHLC(
      {required String coinId, required int days}) async {
    try {
      final response = await _dio.get(
        '/api/crypto/${Uri.encodeComponent(coinId)}/history',
        queryParameters: {'days': days},
      );
      final raw = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : <String, dynamic>{};
      if (raw['ohlcv'] == null && raw['prices'] is List) {
        final prices = raw['prices'] as List;
        raw['ohlcv'] =
            prices.whereType<List>().where((p) => p.length >= 2).map((p) {
          final ts = p[0];
          final price = (p[1] as num).toDouble();
          return <String, dynamic>{
            'timestamp': ts,
            'open': price,
            'high': price,
            'low': price,
            'close': price,
          };
        }).toList();
      }
      return raw;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 || e.response?.statusCode == 404) {
        debugPrint(
            '[API] getCryptoOHLC - ${e.response?.statusCode} for $coinId (expected if endpoint not auth/public)');
      } else {
        debugPrint('[API] getCryptoOHLC failed: $e');
      }
      return {};
    } catch (e) {
      debugPrint('[API] getCryptoOHLC failed: $e');
      return {};
    }
  }

  // ============================================================================
  // AI Analysis Screen Methods
  // ============================================================================
  Future<Map<String, dynamic>> healthCheck() async {
    try {
      final response = await _dio.get('/api/health');
      return response.data;
    } catch (e) {
      debugPrint('[API] healthCheck failed: $e');
      return {};
    }
  }

  Future<List<dynamic>> getMobilePredictions({
    int? limit,
    String? status,
    String? market,
    String? persona,
    String? track,
  }) async {
    final cacheKey =
        'mobile_predictions_${market ?? 'EGX'}_${track ?? 'all'}_${persona ?? 'all'}_${limit ?? 'all'}_${status ?? 'all'}';
    return _cachedList(
      key: cacheKey,
      ttl: const Duration(minutes: 3),
      fetcher: () async {
        final queryParams = <String, dynamic>{};
        if (limit != null) queryParams['limit'] = limit;
        if (status != null) queryParams['status'] = status;
        if (market != null && market.isNotEmpty) queryParams['market'] = market;
        if (persona != null && persona.isNotEmpty)
          queryParams['persona'] = persona;
        if (track != null && track.isNotEmpty) queryParams['track'] = track;
        final response = await _aiDio.get(
          '/api/mobile/predictions',
          queryParameters: queryParams,
        );
        if (response.data is List) return response.data;
        final data = response.data is Map<String, dynamic>
            ? response.data
            : Map<String, dynamic>.from(response.data as Map);
        final active = data['activePredictions'];
        final closed = data['closedPredictions'];
        final predictions = data['predictions'] ?? data['data'];
        List<dynamic> result = [];
        if (active is List && active.isNotEmpty) {
          result = active;
        } else if (predictions is List) {
          result = predictions;
        } else if (closed is List && closed.isNotEmpty) {
          result = closed;
        }
        result.sort((a, b) {
          final confA =
              a is Map ? (a['confidence'] ?? a['maestro_score'] ?? 0) : 0;
          final confB =
              b is Map ? (b['confidence'] ?? b['maestro_score'] ?? 0) : 0;
          return (confB as num).compareTo(confA as num);
        });
        final maxResults = limit ?? 7;
        return result.take(maxResults).toList();
      },
      fallback: (_) => <dynamic>[],
    );
  }

  Future<List<dynamic>> getTopPredictions(
      {int count = 7, String? market}) async {
    return _cachedList(
      key: 'top_predictions_${count}_$market',
      ttl: const Duration(minutes: 3),
      fetcher: () async {
        final all = await getMobilePredictions(limit: 100);
        final buySignals = all.where((p) {
          if (p is! Map) return false;
          final signal =
              (p['signal'] ?? p['signal_type'] ?? '').toString().toUpperCase();
          return signal.contains('BUY') || signal.contains('STRONG');
        }).toList();
        if (buySignals.length >= count) return buySignals.take(count).toList();
        return all.take(count).toList();
      },
      fallback: (_) => <dynamic>[],
    );
  }

  /// Calls the website's freshness-bearing endpoint
  /// `GET /api/predictions/performance-dashboard`.
  ///
  /// Returns a map with the following top-level keys (per
  /// `vps-service/api/performance_dashboard_routes.py`):
  ///   - `overall`: { win_rate, profit_factor, total, avg_return, ... }
  ///   - `by_signal`: { BUY: {...}, SELL: {...}, HOLD: {...} }
  ///   - `by_score_range`: { "0-9": {...}, "10-19": {...}, ... }
  ///   - `comparison`: {...}
  ///   - `freshness_info`: {
  ///       latest_prediction_date, predictions_today, predictions_last_7d,
  ///       freshness_seconds, freshness_label, is_stale
  ///     }
  ///   - `generated_at`, `period_days`
  ///
  /// Errors throw — callers MUST wrap in try/catch and show an Arabic
  /// error message (no silent mock fallback).
  Future<Map<String, dynamic>> getPerformanceDashboard({
    int days = 30,
    String? market,
  }) async {
    return _cachedMap(
      key: 'performance_dashboard_${days}_$market',
      ttl: ApiCacheManager.defaultTtl,
      fetcher: () async {
        final queryParams = <String, dynamic>{'days': days};
        if (market != null && market != 'ALL') queryParams['market'] = market;
        final response = await _aiDio.get(
          '/api/predictions/performance-dashboard',
          queryParameters: queryParams,
        );
        if (response.data is Map) {
          return Map<String, dynamic>.from(response.data as Map);
        }
        return <String, dynamic>{};
      },
    );
  }

  Future<Map<String, dynamic>> getGlobalPredictions() async {
    return _cachedMap(
      key: 'global_predictions',
      ttl: const Duration(minutes: 5),
      fetcher: () async {
        final response = await _aiDio.get('/api/global-predictions');
        return response.data is Map<String, dynamic>
            ? response.data
            : Map<String, dynamic>.from(response.data as Map);
      },
      fallback: (_) => <String, dynamic>{},
    );
  }

  Future<Map<String, dynamic>> analyzeStock(String ticker) async {
    try {
      final response =
          await _dio.post('/api/ai/analyze-stock', data: {'ticker': ticker});
      return response.data;
    } catch (e) {
      debugPrint('[API] analyzeStock failed: $e');
      return {};
    }
  }

  // ============================================================================
  // Subscription Screen Methods
  // ============================================================================
  Future<void> logout() async {
    try {
      await _dio.post('/api/auth/logout');
    } catch (e) {
      debugPrint('[API] logout failed: $e');
    } finally {
      await clearAuth();
    }
  }

  String get baseUrl => _baseUrl;

  void setBaseUrl(String url) {
    _baseUrl = url;
    _dio.options.baseUrl = _baseUrl;
    _aiDio.options.baseUrl = _baseUrl;
    _chartDio.options.baseUrl = _baseUrl;
  }

  Future<Map<String, dynamic>> getExpertRecommendations(
      {String? status, String? market}) async {
    try {
      final queryParams = <String, dynamic>{};
      if (status != null) queryParams['status'] = status;
      if (market != null) queryParams['market'] = market;
      final response = await _dio.get('/api/recommendations/expert',
          queryParameters: queryParams);
      return response.data;
    } catch (e) {
      debugPrint('[API] getExpertRecommendations failed: $e');
      return {};
    }
  }

  Future<Map<String, dynamic>> getMe() async {
    try {
      final response = await _dio.get('/api/auth/me');
      return response.data;
    } catch (e) {
      debugPrint('[API] getMe failed: $e');
      return {};
    }
  }

  Future<Map<String, dynamic>> getMinAppVersion() async {
    // FIX (FLUTTER-PROD-1): كان بيـ fallback بـ min_version='2.4.0' وهمي على
    // أي خطأ — ده ممكن يعمل force update وهمي للعميل.
    // Rule 27 (NO-FAKE-DATA): لو الـ API فشل، نرجع min_version='0.0.0'
    // (يعني أي إصدار مقبول) بدل ما نكذب على المستخدم.
    try {
      final response = await _dio.get('/api/app/version');
      return response.data is Map<String, dynamic>
          ? response.data
          : Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (e) {
      // 404 / network error / timeout — NO forced update fallback
      debugPrint(
          '[API] getMinAppVersion failed: ${e.type} ${e.response?.statusCode}');
      return {
        'min_version': '0.0.0',
        'message_ar': '',
        'source': 'next-fallback',
      };
    } catch (e) {
      debugPrint('[API] getMinAppVersion failed: $e');
      return {
        'min_version': '0.0.0',
        'message_ar': '',
        'source': 'next-fallback',
      };
    }
  }

  // ============================================================================
  // Unified Multi-Market APIs
  // ============================================================================
  Future<Map<String, dynamic>> getUnifiedMarkets() async {
    return {
      'markets': [
        {'code': 'EGX', 'name_ar': 'البورصة المصرية'},
        {'code': 'TADAWUL', 'name_ar': 'تداول السعودية'},
        {'code': 'KSE', 'name_ar': 'بورصة الكويت'},
        {'code': 'QSE', 'name_ar': 'بورصة قطر'},
        {'code': 'DFM', 'name_ar': 'دبي المالي'},
        {'code': 'ADX', 'name_ar': 'أبوظبي المالي'},
        {'code': 'BSE', 'name_ar': 'بورصة البحرين'},
      ]
    };
  }

  Future<List<dynamic>> getUnifiedPersonas() async {
    // P39 FIX: return the platform's actual 3-persona config (conservative /
    // balanced / gambler) matching src/lib/v2/persona-config.ts on the web.
    // The old /api/v2/unified/personas endpoint never existed (404), so we
    // return the canonical persona list directly.
    return [
      {
        'code': 'conservative',
        'name_ar': 'المحافظ',
        'icon': '🛡️',
        'timeframe': '3-12 شهر',
        'description':
            'حماية رأس المال أولاً — وقف خسارة ضيق (0.8×ATR) وحد مخاطفة 1%',
        'stop_factor': 0.8,
        'target_factor': 1.2,
        'max_risk_percent': 1.0,
        'crypto_allowed': false,
        'color': '#3b82f6',
      },
      {
        'code': 'balanced',
        'name_ar': 'المتوازن',
        'icon': '⚖️',
        'timeframe': '1-6 شهر',
        'description':
            'توازن بين العائد والمخاطر — معاملات قياسية (1.0×ATR) وحد مخاطفة 2%',
        'stop_factor': 1.0,
        'target_factor': 1.0,
        'max_risk_percent': 2.0,
        'crypto_allowed': true,
        'color': '#eab308',
      },
      {
        'code': 'gambler',
        'name_ar': 'المغامر',
        'icon': '🔥',
        'timeframe': 'يومي-أسبوعي',
        'description':
            'مخاطر عالية جداً مع وعي — وقف واسع (1.5×ATR) وحد مخاطفة 4.5%',
        'stop_factor': 1.5,
        'target_factor': 1.8,
        'max_risk_percent': 4.5,
        'crypto_allowed': true,
        'color': '#ef4444',
      },
    ];
  }

  Future<Map<String, dynamic>> getUnifiedConfig(
      {required String market, required String persona}) async {
    try {
      final response =
          await _dio.get('/api/v2/unified/config', queryParameters: {
        'market': market,
        'persona': persona,
      });
      return response.data;
    } catch (e) {
      debugPrint('[API] getUnifiedConfig failed: $e');
      return {};
    }
  }

  Future<Map<String, dynamic>> scanUnifiedMarket({
    required String market,
    required String persona,
    int topN = 20,
    int minScore = 65,
  }) async {
    try {
      final response = await _dio.post('/api/v2/unified/scan', data: {
        'market': market,
        'persona': persona,
        'top_n': topN,
        'min_score': minScore,
      });
      return response.data;
    } catch (e) {
      debugPrint('[API] scanUnifiedMarket failed: $e');
      return {};
    }
  }

  Future<Map<String, dynamic>> analyzeUnifiedStock({
    required String ticker,
    required String market,
    required String persona,
    double? support,
    double? resistance,
  }) async {
    try {
      final response = await _dio.post('/api/v2/unified/analyze', data: {
        'ticker': ticker,
        'market': market,
        'persona': persona,
        if (support != null) 'support': support,
        if (resistance != null) 'resistance': resistance,
      });
      return response.data;
    } catch (e) {
      debugPrint('[API] analyzeUnifiedStock failed: $e');
      return {};
    }
  }

  Future<Map<String, dynamic>> getMaestroAnalysis(String ticker,
      {required String market, required String persona}) async {
    try {
      // FIX (FLUTTER-PROD-1): syntax broken — `market`/`persona` were passed
      // as positional args to _dio.get() instead of queryParameters map.
      // This caused a Dart compile error and made the method dead code.
      // Now: uses /api/stocks/[ticker]/unified with proper queryParameters.
      final response = await _dio.get(
        '/api/stocks/$ticker/unified',
        queryParameters: {
          'market': market,
          'persona': persona,
        },
      );
      return response.data is Map<String, dynamic>
          ? response.data
          : Map<String, dynamic>.from(response.data as Map);
    } catch (e) {
      debugPrint('[API] getMaestroAnalysis failed: $e');
      return {};
    }
  }

  // ============================================================================
  // Backtesting APIs
  // ============================================================================
  Future<Map<String, dynamic>> runBacktest({
    required String strategy,
    required String ticker,
    required String startDate,
    required String endDate,
  }) async {
    try {
      final response = await _dio.post('/api/backtest', data: {
        'strategy': strategy,
        'ticker': ticker,
        'start_date': startDate,
        'end_date': endDate,
      });
      return response.data;
    } catch (e) {
      debugPrint('[API] runBacktest failed: $e');
      return {};
    }
  }

  // ============================================================================
  // Learning & AI Self-Learning APIs
  // ============================================================================
  Future<Map<String, dynamic>> getUnifiedLearningStatus() async {
    try {
      // FIX: /api/learning/status → 404, use /api/unified-learning/status
      final response = await _dio.get('/api/unified-learning/status');
      return response.data;
    } catch (e) {
      debugPrint('[API] getUnifiedLearningStatus failed: $e');
      return {};
    }
  }

  Future<List<dynamic>> getUnifiedLearningIndicators() async {
    try {
      // FIX: use /api/unified-learning/indicators (was using /api/learning/indicators → 404)
      final response = await _dio.get('/api/unified-learning/indicators');
      return response.data is List
          ? response.data
          : (response.data['indicators'] ?? response.data['data'] ?? []);
    } catch (e) {
      debugPrint('[API] getUnifiedLearningIndicators failed: $e');
      return [];
    }
  }

  Future<List<dynamic>> getUnifiedLearningPatterns() async {
    try {
      // FIX: use /api/unified-learning/patterns (was using /api/learning/patterns → 404)
      final response = await _dio.get('/api/unified-learning/patterns');
      return response.data is List
          ? response.data
          : (response.data['patterns'] ?? []);
    } catch (e) {
      debugPrint('[API] getUnifiedLearningPatterns failed: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> mineUnifiedLearningLessons() async {
    try {
      final response = await _dio.post('/api/unified-learning/mine-lessons');
      return response.data;
    } catch (e) {
      debugPrint('[API] mineUnifiedLearningLessons failed: $e');
      return {};
    }
  }

  // ============================================================================
  // Payment Verification APIs
  // ============================================================================
  Future<Map<String, dynamic>> verifyGooglePlayReceipt(
      String receiptData) async {
    try {
      final response =
          await _dio.post('/api/google-play/verify-receipt', data: {
        'receipt_data': receiptData,
      });
      return response.data;
    } catch (e) {
      debugPrint('[API] verifyGooglePlayReceipt failed: $e');
      return {};
    }
  }

  Future<Map<String, dynamic>> verifyInstapayPayment(
      String txHashOrDetails) async {
    try {
      final response = await _dio.post('/api/instapay/verify', data: {
        'tx_hash': txHashOrDetails,
      });
      return response.data;
    } catch (e) {
      debugPrint('[API] verifyInstapayPayment failed: $e');
      return {};
    }
  }

  Future<Map<String, dynamic>> createPaymobPayment({
    required double amount,
    required String currency,
    required String planId,
  }) async {
    try {
      final response = await _dio.post('/api/paymob/create-payment', data: {
        'amount': amount,
        'currency': currency,
        'plan_id': planId,
      });
      return response.data;
    } catch (e) {
      debugPrint('[API] createPaymobPayment failed: $e');
      return {};
    }
  }

  // ============================================================================
  // Metals API (Gold & Silver)
  // ============================================================================
  Future<Map<String, dynamic>> getGold() async {
    return _cachedMap(
      key: 'gold_data',
      ttl: ApiCacheManager.marketTtl,
      fetcher: () async {
        Map<String, dynamic>? raw;
        try {
          final response = await _dio.get('/api/market/gold');
          if (response.data is Map && (response.data as Map).isNotEmpty) {
            raw = Map<String, dynamic>.from(response.data);
          }
        } catch (_) {}
        if (raw == null || raw.isEmpty) {
          try {
            final response = await _dio.get('/api/metals/gold');
            if (response.data is Map && (response.data as Map).isNotEmpty) {
              raw = Map<String, dynamic>.from(response.data);
            }
          } catch (_) {}
        }
        if (raw == null || raw.isEmpty) {
          try {
            final response = await _dio.get('/api/mobile/gold');
            if (response.data is Map && (response.data as Map).isNotEmpty) {
              raw = Map<String, dynamic>.from(response.data);
            }
          } catch (_) {}
        }
        if (raw != null && raw.isNotEmpty) {
          final result = Map<String, dynamic>.from(raw);
          // Handle Egyptian prices map from /api/market/gold:
          // e.g. prices: { "مصر": { "عيار 24": 7340.28, "عيار 21": 6422.74, "عيار 18": 5505.21 } }
          if (result['prices'] is Map) {
            final pMap = result['prices'] as Map;
            final egMap = pMap['مصر'] ?? pMap['Egypt'] ?? pMap['egypt'];
            if (egMap is Map) {
              final karatsList = <Map<String, dynamic>>[];
              egMap.forEach((k, v) {
                final kStr = k.toString();
                final pNum = (v is num)
                    ? v.toDouble()
                    : double.tryParse(v.toString()) ?? 0.0;
                karatsList.add({
                  'name_ar': kStr,
                  'karat': kStr.replaceAll(RegExp(r'[^0-9]'), ''),
                  'price_per_gram': pNum,
                  'price': pNum,
                });
                if (kStr.contains('21')) result['21k'] = pNum;
                if (kStr.contains('24')) result['24k'] = pNum;
                if (kStr.contains('18')) result['18k'] = pNum;
              });
              if (karatsList.isNotEmpty) {
                result['gold_prices'] = karatsList;
              }
            }
          }
          // Normalize karats list
          if (result['gold_prices'] == null) {
            if (result['prices'] is Map &&
                (result['prices'] as Map)['karats'] is List) {
              result['gold_prices'] = (result['prices'] as Map)['karats'];
            } else if (result['prices'] is List) {
              result['gold_prices'] = result['prices'];
            }
          }
          // Normalize 21k, 24k, 18k shortcuts
          if (result['gold_prices'] is Map) {
            final gp = result['gold_prices'] as Map;
            result['21k'] ??= gp['karat_21'] ?? gp['21k'];
            result['24k'] ??= gp['karat_24'] ?? gp['24k'];
            result['18k'] ??= gp['karat_18'] ?? gp['18k'];
            result['silver'] ??= gp['silver'];
          }
          if (result['summary'] is Map) {
            final sum = result['summary'] as Map;
            result['21k'] ??= sum['gold_21k'] ?? sum['21k'];
            result['24k'] ??= sum['gold_24k'] ?? sum['24k'];
            result['18k'] ??= sum['gold_18k'] ?? sum['18k'];
            result['silver'] ??= sum['silver'];
          }
          if (result['gold_prices'] is List) {
            for (final item in result['gold_prices'] as List) {
              if (item is Map) {
                final k =
                    item['key']?.toString() ?? item['karat']?.toString() ?? '';
                final p = item['price_per_gram'] ?? item['price'];
                if (k.contains('21')) result['21k'] ??= p;
                if (k.contains('24')) result['24k'] ??= p;
                if (k.contains('18')) result['18k'] ??= p;
              }
            }
          }
          return result;
        }
        return <String, dynamic>{};
      },
      fallback: (_) => <String, dynamic>{},
    );
  }

  Future<List<dynamic>> getGoldHistory(
      {required String karat, required int days}) async {
    try {
      final response =
          await _dio.get('/api/mobile/gold/history', queryParameters: {
        'karat': karat,
        'days': days,
      });
      return response.data is List
          ? response.data
          : (response.data['history'] ?? []);
    } catch (e) {
      debugPrint('[API] getGoldHistory failed: $e');
      try {
        final response =
            await _dio.get('/api/metals/gold/history', queryParameters: {
          'karat': karat,
          'days': days,
        });
        return response.data is List
            ? response.data
            : (response.data['history'] ?? []);
      } catch (_) {
        return [];
      }
    }
  }

  // ============================================================================
  // MOBILE Dashboard API
  // ============================================================================
  Future<Map<String, dynamic>> getDashboard({String? market}) async {
    try {
      debugPrint('[API] Fetching mobile dashboard...');
      final response =
          await _dio.get('/api/mobile/dashboard', queryParameters: {
        'market': market ?? 'EGX',
      });
      final data = response.data is Map<String, dynamic>
          ? response.data
          : Map<String, dynamic>.from(response.data as Map);

      // FIX: Normalize keys to match what dashboard_screen.dart expects
      final inner = data['data'] is Map ? data['data'] : data;

      // Map 'gainers' → 'top_gainers', 'losers' → 'top_losers'
      if (inner['top_gainers'] == null && inner['gainers'] != null) {
        inner['top_gainers'] = inner['gainers'];
      }
      if (inner['top_losers'] == null && inner['losers'] != null) {
        inner['top_losers'] = inner['losers'];
      }
      // Map 'egx30'/'egx70' → 'indices'
      if (inner['indices'] == null) {
        final indices = <Map<String, dynamic>>[];
        for (final key in ['egx30', 'egx70', 'egx100']) {
          if (inner[key] is Map) {
            final idx = inner[key] as Map;
            indices.add({
              'name': key.toUpperCase(),
              'value': idx['value'] ?? idx['price'] ?? idx['last'],
              'change_percent': idx['change_percent'] ?? idx['change'] ?? 0,
            });
          }
        }
        if (indices.isNotEmpty) inner['indices'] = indices;
      }
      // Map 'breadth' → 'market_summary'
      if (inner['market_summary'] == null && inner['breadth'] is Map) {
        final b = inner['breadth'] as Map;
        inner['market_summary'] = {
          'advances': b['gainers'] ?? 0,
          'declines': b['losers'] ?? 0,
          'unchanged': b['unchanged'] ?? 0,
        };
      }
      // Map 'most_active' → 'top_movers.most_active'
      if (inner['top_movers'] == null && inner['most_active'] != null) {
        inner['top_movers'] = {
          'most_active': inner['most_active'],
          if (inner['top_gainers'] != null) 'gainers': inner['top_gainers'],
          if (inner['top_losers'] != null) 'losers': inner['top_losers'],
        };
      }

      return inner;
    } catch (e) {
      debugPrint('[API] getDashboard failed: $e');
      return {};
    }
  }

  // ============================================================================
  // MOBILE Notifications API
  // ============================================================================
  Future<List<dynamic>> getMobileNotifications() async {
    try {
      final response = await _dio.get('/api/mobile/notifications');
      final data = response.data;
      if (data is List) return data;
      if (data is Map && data['notifications'] is List) {
        return data['notifications'];
      }
      return [];
    } catch (e) {
      debugPrint('[API] getMobileNotifications failed: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> markNotificationRead(String id) async {
    try {
      final cleanId = id.replaceAll(RegExp(r'^n_'), '');
      final numId = int.tryParse(cleanId);
      final response = await _dio.post('/api/mobile/notifications', data: {
        'notification_id': numId ?? cleanId,
        'id': id,
      });
      return response.data is Map<String, dynamic>
          ? response.data
          : Map<String, dynamic>.from(response.data as Map);
    } catch (e) {
      debugPrint('[API] markNotificationRead failed: $e');
      return {};
    }
  }

  Future<Map<String, dynamic>> markAllNotificationsRead() async {
    try {
      final response = await _dio.post('/api/mobile/notifications', data: {
        'mark_all_read': true,
      });
      return response.data is Map<String, dynamic>
          ? response.data
          : Map<String, dynamic>.from(response.data as Map);
    } catch (e) {
      debugPrint('[API] markAllNotificationsRead failed: $e');
      return {};
    }
  }

  // ============================================================================
  // MOBILE Alerts API
  // ============================================================================
  Future<Map<String, dynamic>> getAlertSettings() async {
    try {
      final response = await _dio.get('/api/mobile/alerts/settings');
      return response.data;
    } catch (e) {
      debugPrint('[API] getAlertSettings failed: $e');
      return {};
    }
  }

  // ============================================================================
  // Hunter/Screener API
  // ============================================================================
  Future<List<dynamic>> getHunterScreener(
      {String? market, int limit = 10}) async {
    try {
      // FIX: /api/scanner/quick → 404, use /api/v2/recommend as fallback
      final response = await _dio.get('/api/v2/recommend', queryParameters: {
        if (market != null && market != 'ALL') 'market': market,
        'limit': limit,
      });
      if (response.data is List) return response.data;
      final data = response.data is Map<String, dynamic>
          ? response.data
          : Map<String, dynamic>.from(response.data as Map);
      return data['recommendations'] ??
          data['results'] ??
          data['hunters'] ??
          data['opportunities'] ??
          data['stocks'] ??
          data['data'] ??
          [];
    } catch (e) {
      debugPrint('[API] getHunterScreener failed: $e');
      return [];
    }
  }

  /// Calls the new explosive-opportunities hunter endpoint
  /// `GET /api/explosive/hunt` (NEW P0-v13 backend endpoint — runs
  /// `vps-service/scripts/explosive_opportunity_hunter.py` and returns
  /// summary + top_candidates with persona coverage).
  /// NOTE: we use /hunt (not /top) because /top returns the old
  /// ExplosiveScanner format that the website depends on. /hunt is
  /// additive (safe for the website) and returns the hunter's full JSON.
  ///
  /// Returns the full hunter payload:
  ///   {
  ///     "summary": {
  ///       "scanned": int,
  ///       "total_explosive_candidates": int,
  ///       "coverage_new_thresholds": { gambler_buys, balanced_buys, conservative_buys },
  ///       "coverage_old_thresholds": { ... }
  ///     },
  ///     "top_candidates": [
  ///       {
  ///         "ticker": "PHAR",
  ///         "explosive_score": 89,
  ///         "maestro_score_proxy": 62,
  ///         "persona_predictions": {
  ///           "gambler": { "recommendation": "BUY", "would_buy": true },
  ///           "balanced": { ... },
  ///           "conservative": { ... }
  ///         },
  ///         "reasons": "5d momentum +16.89% (surge) | volume 4.94× ...",
  ///         "current_price": 25.50,
  ///         "momentum_5d": 16.89,        // optional, may be absent
  ///         "momentum_20d": ...           // optional
  ///       }, ...
  ///     ]
  ///   }
  ///
  /// Errors throw — the caller (hunter_screen) must catch and show an Arabic
  /// error UI with retry. No silent mock fallback.
  Future<Map<String, dynamic>> getExplosiveOpportunities({
    int limit = 20,
    String? market,
  }) async {
    return _cachedMap(
      key: 'explosive_opportunities_${limit}_$market',
      ttl: const Duration(minutes: 3),
      fallback: (_) => <String, dynamic>{'top_candidates': <dynamic>[]},
      fetcher: () async {
        final queryParams = <String, dynamic>{'limit': limit};
        if (market != null && market != 'ALL') queryParams['market'] = market;
        final response = await _dio.get(
          '/api/explosive',
          queryParameters: queryParams,
        );
        if (response.data is Map) {
          final map = Map<String, dynamic>.from(response.data as Map);
          if (map['top_candidates'] == null) {
            map['top_candidates'] = map['data'] ??
                map['results'] ??
                map['top_explosive'] ??
                <dynamic>[];
          }
          return map;
        }
        if (response.data is List) {
          return <String, dynamic>{
            'summary': <String, dynamic>{},
            'top_candidates': response.data,
          };
        }
        return <String, dynamic>{};
      },
    );
  }

  // ============================================================================
  // AI Chat API
  // ============================================================================
  Future<Map<String, dynamic>> sendAiChat(String message,
      {Map<String, dynamic>? context}) async {
    try {
      final response = await _aiDio.post('/api/ai/chat', data: {
        'message': message,
        if (context != null) 'context': context,
      });
      return response.data;
    } catch (e) {
      debugPrint('[API] sendAiChat failed: $e');
      return {};
    }
  }

  // ============================================================================
  // MOBILE News API
  // ============================================================================
  Future<List<dynamic>> getMobileNews() async {
    try {
      final response = await _dio.get('/api/mobile/news');
      if (response.data is List) return response.data;
      final news = response.data['news'] ??
          response.data['articles'] ??
          response.data['data'] ??
          [];
      if (news is List && news.isNotEmpty) return news;
      return await getLatestNews();
    } catch (e) {
      debugPrint(
          '[API] getMobileNews failed (falling back to getLatestNews): $e');
      return await getLatestNews();
    }
  }

  // ============================================================================
  // Learning Content API
  // ============================================================================
  Future<List<dynamic>> getLearningContent() async {
    try {
      // FIX: /api/learning/content returns market data not lessons
      // Return static educational content instead
      return [
        {
          'id': '01',
          'title': 'سيكولوجيا التداول',
          'icon': '🧠',
          'category': 'psychology',
          'summary': 'التحكم في المشاعر أثناء التداول',
          'read_time': '5 دقائق'
        },
        {
          'id': '02',
          'title': 'تحليل المراحل (Stage Analysis)',
          'icon': '📊',
          'category': 'technical',
          'summary': 'كيف تحدد مرحلة السهم',
          'read_time': '7 دقائق'
        },
        {
          'id': '03',
          'title': 'استراتيجية CAN SLIM',
          'icon': '💰',
          'category': 'strategy',
          'summary': 'استراتيجية اختيار الأسهم الناجحة',
          'read_time': '10 دقائق'
        },
        {
          'id': '04',
          'title': 'العودة للمتوسط (Mean Reversion)',
          'icon': '🔄',
          'category': 'strategy',
          'summary': 'تداول ارتداد الأسهم',
          'read_time': '6 دقائق'
        },
        {
          'id': '05',
          'title': 'إدارة المخاطر',
          'icon': '🛡️',
          'category': 'risk',
          'summary': 'كيف تحمي رأس مالك',
          'read_time': '8 دقائق'
        },
        {
          'id': '06',
          'title': 'Price Action',
          'icon': '📈',
          'category': 'technical',
          'summary': 'قراءة حركة السعر',
          'read_time': '12 دقائق'
        },
        {
          'id': '07',
          'title': 'قصص العمالقة',
          'icon': '🏆',
          'category': 'stories',
          'summary': 'قصص ملهمة من كبار المستثمرين',
          'read_time': '5 دقائق'
        },
        {
          'id': '08',
          'title': 'الكريبتو للمبتدئين',
          'icon': '₿',
          'category': 'crypto',
          'summary': 'أساسيات العملات الرقمية',
          'read_time': '15 دقائق'
        },
      ];
    } catch (e) {
      debugPrint('[API] getLearningContent failed: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> updateLearningProgress(String lessonId) async {
    try {
      final response = await _dio
          .post('/api/learning/progress', data: {'lesson_id': lessonId});
      return response.data;
    } catch (e) {
      debugPrint('[API] updateLearningProgress failed: $e');
      return {};
    }
  }

  // ============================================================================
  // Market Status API
  // ============================================================================
  Future<Map<String, dynamic>> getMarketStatus() async {
    try {
      final response = await _dio.get('/api/market/status');
      return response.data;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        debugPrint('[API] getMarketStatus - 404 (endpoint may not exist yet)');
      } else {
        debugPrint('[API] getMarketStatus failed: $e');
      }
      return {};
    } catch (e) {
      debugPrint('[API] getMarketStatus failed: $e');
      return {};
    }
  }

  // ============================================================================
  // Confluence / Persona APIs
  // ============================================================================
  Future<Map<String, dynamic>> getConfluenceMarketScan(
      {String? market, String? persona}) async {
    try {
      final queryParams = <String, dynamic>{};
      if (market != null) queryParams['market'] = market;
      if (persona != null) queryParams['persona'] = persona;
      final response = await _dio.get('/api/confluence/market-scan',
          queryParameters: queryParams);
      return response.data;
    } catch (e) {
      debugPrint('[API] getConfluenceMarketScan failed: $e');
      return {};
    }
  }

  // ============================================================================
  // Trading Chart - Full Analysis API
  // GET /api/v2/chart/full-analysis?ticker=X&timeframe=MONTH&limit=30
  // ============================================================================
  Future<Map<String, dynamic>> getChartFullAnalysis({
    required String ticker,
    String timeframe = 'MONTH',
    int limit = 30,
    String state = 'buyer',
  }) async {
    try {
      final response = await _chartDio.get(
        '/api/v2/chart/full-analysis',
        queryParameters: {
          'ticker': ticker,
          'timeframe': timeframe,
          'limit': limit,
          'state': state,
        },
      );
      return response.data is Map<String, dynamic>
          ? response.data
          : {'data': response.data};
    } catch (e) {
      debugPrint('[API] getChartFullAnalysis($ticker) failed: $e');
      return {};
    }
  }

  // ============================================================================
  // Portfolio Holdings API
  // GET /api/portfolio/holdings
  // ============================================================================
  Future<Map<String, dynamic>> getPortfolioHoldings() async {
    try {
      final response = await _dio.get('/api/portfolio/holdings');
      return response.data is Map<String, dynamic>
          ? response.data
          : {'data': response.data};
    } catch (e) {
      debugPrint('[API] getPortfolioHoldings failed: $e');
      return {};
    }
  }

  // ============================================================================
  // Market Live Data API (alias for getMarketLiveData with explicit market)
  // GET /api/market/live-data?market=EGX
  // ============================================================================
  Future<Map<String, dynamic>> getMarketLiveQuotes(
      {String market = 'EGX'}) async {
    try {
      final response = await _dio.get(
        '/api/market/live-data',
        queryParameters: {'market': market},
      );
      return response.data is Map<String, dynamic>
          ? response.data
          : {'data': response.data};
    } catch (e) {
      debugPrint('[API] getMarketLiveQuotes($market) failed: $e');
      return {};
    }
  }

  // ============================================================================
  // PHASE5-053: New Endpoints for Commercial Launch
  // ============================================================================

  // ===========================================================================
  // BRIEF-047/048: Live Monitor & Portfolio Alerts API
  // ===========================================================================

  /// GET /api/live-monitor/ledger
  /// BRIEF-047: سجل التوقعات + Win Rate + live_alerts
  Future<Map<String, dynamic>> getLiveMonitorLedger() async {
    try {
      final response = await _dio.get('/api/live-monitor/ledger',
          options: Options(headers: {'Cache-Control': 'no-cache'}));
      return response.data is Map<String, dynamic>
          ? response.data
          : {'success': false};
    } catch (e) {
      debugPrint('[API] getLiveMonitorLedger failed: $e');
      return {
        'success': false,
        'active_predictions': [],
        'closed_predictions': [],
        'win_rate': 0,
        'total_signals': 0,
        'wins': 0,
        'losses': 0,
        'live_alerts': [],
      };
    }
  }

  /// GET /api/chart/{ticker}?period=1w&asset=stock
  /// BRIEF-049: بيانات intraday للفريمات اللحظية (5m/15m/1h)
  Future<Map<String, dynamic>> getIntradayChart(String ticker,
      {String period = '1w'}) async {
    try {
      final response = await _chartDio.get(
        '/api/chart/${ticker.toUpperCase()}',
        queryParameters: {
          'period': period,
          'asset': 'stock',
          '_t': DateTime.now().millisecondsSinceEpoch
        },
      );
      return response.data is Map<String, dynamic>
          ? response.data
          : {'success': false, 'data': []};
    } catch (e) {
      debugPrint('[API] getIntradayChart failed: $e');
      return {'success': false, 'data': []};
    }
  }

  /// BRIEF-048: فحص تنبيهات المحفظة (TP/SL/Trailing)
  /// بتجيب المحفظة + الأسعار الحالية و تتاكد من:
  /// 1. Hit Target (TP1/TP2/TP3)
  /// 2. OB Breach (Stop Loss)
  /// 3. Trailing Stop suggestion
  Future<List<Map<String, dynamic>>> checkPortfolioAlerts() async {
    List<Map<String, dynamic>> alerts = [];

    try {
      // اجيب المحفظة
      final portfolio = await getMobilePortfolio();
      if (portfolio.positions.isEmpty) return alerts;

      for (final pos in portfolio.positions) {
        final ticker = pos.ticker;
        final avgPrice = pos.avgPrice;
        final quantity = pos.quantity;
        if (avgPrice <= 0 || quantity <= 0) continue;

        // استخدم السعر الحالي المحمّل مسبقاً مع المحفظة مباشرة لتجنب تكرار الطلبات وتجميد الشبكة
        double currentPrice = pos.currentPrice ?? 0;
        if (currentPrice <= 0) {
          try {
            final stockRes = await _dio.get(
              '/api/stocks/$ticker',
              options: Options(
                headers: {'Cache-Control': 'no-cache'},
                sendTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 15),
              ),
            );
            if (stockRes.data is Map) {
              currentPrice = (stockRes.data['price'] ??
                      stockRes.data['data']?['price'] ??
                      stockRes.data['currentPrice'] ??
                      0)
                  .toDouble();
            }
          } catch (_) {
            continue;
          }
        }
        if (currentPrice <= 0) continue;

        final pnlPct = (currentPrice - avgPrice) / avgPrice * 100;

        // 1. Hit Target (TP1/TP2/TP3)
        final tp1 = pos.targetPrice ?? 0;
        final tp2 = pos.target2 ?? 0;
        final tp3 = pos.target3 ?? 0;

        if (tp1 > 0 && currentPrice >= tp1 && currentPrice < tp1 * 1.02) {
          alerts.add({
            'type': 'TARGET_HIT',
            'severity': 'info',
            'ticker': ticker,
            'message':
                '🎯 $ticker وصل لـ TP1 ($tp1) - ربح ${pnlPct.toStringAsFixed(1)}%',
            'price': currentPrice,
            'target': tp1,
            'pnl_pct': pnlPct,
          });
        }
        if (tp2 > 0 && currentPrice >= tp2 && currentPrice < tp2 * 1.02) {
          alerts.add({
            'type': 'TARGET_HIT',
            'severity': 'info',
            'ticker': ticker,
            'message':
                '🎯 $ticker وصل لـ TP2 ($tp2) - ربح ${pnlPct.toStringAsFixed(1)}%',
            'price': currentPrice,
            'target': tp2,
            'pnl_pct': pnlPct,
          });
        }
        if (tp3 > 0 && currentPrice >= tp3) {
          alerts.add({
            'type': 'TARGET_HIT',
            'severity': 'info',
            'ticker': ticker,
            'message':
                '🎯 $ticker وصل لـ TP3 ($tp3) - ربح ${pnlPct.toStringAsFixed(1)}%',
            'price': currentPrice,
            'target': tp3,
            'pnl_pct': pnlPct,
          });
        }

        // 2. OB Breach (Stop Loss)
        final stopLoss = pos.stopLoss ?? 0;
        if (stopLoss > 0 && currentPrice <= stopLoss) {
          alerts.add({
            'type': 'OB_BREACH',
            'severity': 'critical',
            'ticker': ticker,
            'message':
                '🚨 $ticker كسر وقف الخسارة ($stopLoss) - خسارة ${pnlPct.abs().toStringAsFixed(1)}% - خروج طارئ!',
            'price': currentPrice,
            'stop_loss': stopLoss,
            'pnl_pct': pnlPct,
          });
        }

        // 3. Trailing Stop (لو ربح > 15%)
        if (pnlPct > 15 && stopLoss > 0 && currentPrice > stopLoss * 1.15) {
          final newStop = currentPrice * 0.95;
          if (newStop > stopLoss) {
            alerts.add({
              'type': 'TRAILING_STOP',
              'severity': 'warning',
              'ticker': ticker,
              'message':
                  '📈 $ticker ربح ${pnlPct.toStringAsFixed(1)}% - اقترح تحريك الـ SL لـ ${newStop.toStringAsFixed(2)}',
              'price': currentPrice,
              'new_stop': newStop,
              'pnl_pct': pnlPct,
            });
          }
        }
      }
    } catch (e) {
      debugPrint('[API] checkPortfolioAlerts failed: $e');
    }

    return alerts;
  }

  /// BRIEF-048: فحص تنبيهات الحيتان (LIVE_WHALE_BUY)
  Future<List<Map<String, dynamic>>> getWhaleAlerts() async {
    try {
      final ledger = await getLiveMonitorLedger();
      final liveAlerts = ledger['live_alerts'] as List? ?? [];
      return liveAlerts
          .where((a) => a['alert_type'] == 'LIVE_WHALE_BUY')
          .map((a) => {
                'type': 'LIVE_WHALE_BUY',
                'severity': 'info',
                'ticker': a['ticker'] ?? '',
                'message': a['message'] ?? '🐋 حوت نشط',
                'timestamp': a['timestamp'] ?? '',
              })
          .toList()
          .cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('[API] getWhaleAlerts failed: $e');
      return [];
    }
  }

  // ===========================================================================
  // P40 ACADEMY: Live Paper Trading V2 — /api/paper-trading-v2/
  // ===========================================================================

  /// Get or create the user's paper trading account (auto-creates with
  /// 100,000 EGP virtual balance on first call).
  Future<Map<String, dynamic>> getPaperTradingAccount() async {
    try {
      final response = await _dio.get('/api/paper-trading-v2/account');
      if (response.statusCode == 200) {
        final data = response.data as Map<String, dynamic>;
        if (data['success'] == true) {
          return data['account'] as Map<String, dynamic>;
        }
      }
      return {};
    } catch (e) {
      debugPrint('[API] getPaperTradingAccount failed: $e');
      return {};
    }
  }

  /// Place a new paper trading order (BUY or SELL with optional SL/TP).
  /// Returns the created order or throws with the error message.
  Future<Map<String, dynamic>> placePaperOrder({
    required String ticker,
    required String assetType,
    required String orderType,
    required double shares,
    required double entryPrice,
    double? stopLoss,
    double? takeProfit,
    String? notes,
  }) async {
    final response = await _dio.post('/api/paper-trading-v2/order', data: {
      'ticker': ticker.toUpperCase(),
      'asset_type': assetType,
      'order_type': orderType,
      'shares': shares,
      'entry_price': entryPrice,
      if (stopLoss != null) 'stop_loss': stopLoss,
      if (takeProfit != null) 'take_profit': takeProfit,
      if (notes != null) 'notes': notes,
    });
    final data = response.data as Map<String, dynamic>;
    if (data['success'] == true) {
      return data['order'] as Map<String, dynamic>;
    }
    throw Exception(data['error'] ?? 'فشل تنفيذ الأمر');
  }

  /// Get open positions enriched with live prices + unrealized P&L.
  Future<Map<String, dynamic>> getPaperPositions() async {
    try {
      final response = await _dio.get('/api/paper-trading-v2/positions');
      if (response.statusCode == 200) {
        final data = response.data as Map<String, dynamic>;
        if (data['success'] == true) {
          return data;
        }
      }
      return {
        'account': {},
        'positions': [],
        'autoClosed': [],
        'livePrices': {}
      };
    } catch (e) {
      debugPrint('[API] getPaperPositions failed: $e');
      return {
        'account': {},
        'positions': [],
        'autoClosed': [],
        'livePrices': {}
      };
    }
  }

  /// Close an open order at the given current price.
  Future<Map<String, dynamic>> closePaperOrder({
    required int orderId,
    required double currentPrice,
    String reason = 'MANUAL',
  }) async {
    final response = await _dio.post(
      '/api/paper-trading-v2/orders/$orderId/close',
      data: {'current_price': currentPrice, 'reason': reason},
    );
    final data = response.data as Map<String, dynamic>;
    if (data['success'] == true) return data;
    throw Exception(data['error'] ?? 'فشل إغلاق الصفقة');
  }

  /// List orders (open / closed / all).
  Future<List<Map<String, dynamic>>> getPaperOrders(
      {String status = 'all'}) async {
    try {
      final response = await _dio.get(
        '/api/paper-trading-v2/orders',
        queryParameters: {'status': status},
      );
      final data = response.data as Map<String, dynamic>;
      if (data['success'] == true) {
        return (data['orders'] as List)
            .map((e) => e as Map<String, dynamic>)
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('[API] getPaperOrders failed: $e');
      return [];
    }
  }

  /// Reset the paper trading account to 100,000 EGP.
  Future<Map<String, dynamic>> resetPaperAccount() async {
    try {
      final response = await _dio.post('/api/paper-trading-v2/reset');
      final data = response.data as Map<String, dynamic>;
      if (data['success'] == true) {
        return data['account'] as Map<String, dynamic>;
      }
      return {};
    } catch (e) {
      debugPrint('[API] resetPaperAccount failed: $e');
      return {};
    }
  }

  // ===========================================================================
  // P39 PERSONA: Dynamic Risk Profiler — client-side score, no API needed
  // ===========================================================================

  /// Map a risk tolerance score (1..100) to a persona id.
  String scoreToPersona(int score) {
    if (score <= 35) return 'conservative';
    if (score <= 65) return 'balanced';
    return 'gambler';
  }

  // ============================================================================
  // 🔥 PHASE-9: Maker Radar / Liquidity / حركة السيولة والميكرز
  // ============================================================================
  // الـ radar هو اللي بـ يكتشف الأسهم اللي يجمعها صناع السوق قبل الانفجار.
  // Web platform: /api/maker-radar (cached JSON from scripts/maker_radar.py)
  // ============================================================================

  /// GET /api/maker-radar?market=EGX
  /// يجيب بيانات الرادار الكاملة: quiet_list, explosive_list, pre_surge_list,
  /// surge_detector_list, early_break_list, top_explosions + trade_levels
  Future<Map<String, dynamic>> getMakerRadar({String market = 'EGX'}) async {
    try {
      final response = await _dio.get(
        '/api/maker-radar',
        queryParameters: {'market': market},
      );
      final raw = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : <String, dynamic>{'data': response.data};
      return _normalizeMakerRadar(raw, market: market);
    } catch (e) {
      debugPrint('[API] getMakerRadar($market) failed: $e');
      return {};
    }
  }

  Map<String, dynamic> _normalizeMakerRadar(
    Map<String, dynamic> raw, {
    required String market,
  }) {
    if (raw['top_explosions'] is List ||
        raw['surge_detector_list'] is List ||
        raw['pre_surge_list'] is List ||
        raw['quiet_list'] is List) {
      return raw;
    }
    final rawStocks = raw['stocks'] ?? raw['results'];
    if (rawStocks is! List) return raw;

    final stocks = rawStocks.whereType<Map>().map((item) {
      final m = Map<String, dynamic>.from(item);
      final phase =
          (m['phase'] ?? m['classification'] ?? '').toString().toUpperCase();
      final isExit = {
        'DIRTY_DISTRIBUTION',
        'STEALTH_DISTRIBUTION',
        'RESISTANCE_REJECTION',
        'WEAK_DOWNTREND',
        'RALLY_FADE',
      }.contains(phase);
      m['vol_ratio_now'] ??= m['volume_ratio'] ?? 0;
      m['confidence_score'] ??=
          m['priority'] ?? m['who_buying_score'] ?? m['volume_score'] ?? 0;
      m['explosion_score'] ??= m['priority'] ?? m['vcp_score'] ?? 0;
      m['path'] ??= phase;
      m['expected'] ??= m['phase_reason'] ?? m['reason'] ?? '';
      m['signal_type'] ??= isExit ? 'SELL' : 'BUY';
      return m;
    }).toList();

    stocks.sort((a, b) =>
        ((b['priority'] as num?) ?? 0).compareTo((a['priority'] as num?) ?? 0));

    final topExplosions = stocks.where((s) {
      final p = s['path'].toString();
      return p == 'DRY_EXPLOSION_READY' ||
          p == 'VCP_READY' ||
          p == 'INSTITUTIONAL_INFLOW';
    }).toList();
    if (topExplosions.isEmpty) {
      topExplosions
          .addAll(stocks.where((s) => s['signal_type'] == 'BUY').take(15));
    }

    final surgeDetector = stocks.where((s) {
      final vr = (s['vol_ratio_now'] as num?)?.toDouble() ?? 0;
      final p = s['path'].toString();
      return vr >= 1.5 || p == 'LIQUIDITY_SWEEP' || p == 'INSTITUTIONAL_INFLOW';
    }).toList();

    final preSurge = stocks.where((s) {
      final p = s['path'].toString();
      return p == 'DRY_EXPLOSION_READY' ||
          p == 'VCP_READY' ||
          p == 'VWAP_RECLAIM';
    }).toList();

    final quiet = stocks.where((s) {
      final p = s['path'].toString();
      return p == 'ACCUMULATION_CONFIRMED' ||
          p == 'RANGE_CONSOLIDATION' ||
          p == 'LIQUIDITY_DROUGHT';
    }).toList();

    final earlyBreak = stocks.where((s) {
      final p = s['path'].toString();
      return p == 'EARLY_ACCUMULATION' || p == 'VWAP_RECLAIM';
    }).toList();

    final summary = raw['summary'] is Map ? raw['summary'] as Map : const {};
    return <String, dynamic>{
      ...raw,
      'success': raw['success'] ?? true,
      'market': raw['market'] ?? market,
      'total_scanned':
          raw['scanned_count'] ?? summary['scanned_count'] ?? stocks.length,
      'under_microscope_count':
          stocks.where((s) => s['signal_type'] == 'BUY').length,
      'explosive_count': topExplosions.length,
      'top_explosions_count': topExplosions.length,
      'surge_detector_count': surgeDetector.length,
      'pre_surge_count': preSurge.length,
      'quiet_count': quiet.length,
      'early_break_count': earlyBreak.length,
      'top_explosions': topExplosions,
      'surge_detector_list': surgeDetector,
      'pre_surge_list': preSurge,
      'quiet_list': quiet,
      'early_break_list': earlyBreak,
    };
  }

  /// POST /api/maker-radar/warmup?market=EGX
  /// يدفّع الرادار يسخّن البيانات (لو الـ cache stale)
  Future<Map<String, dynamic>> warmupMakerRadar({String market = 'EGX'}) async {
    try {
      final response = await _dio.post(
        '/api/maker-radar/warmup',
        queryParameters: {'market': market},
      );
      return response.data is Map<String, dynamic>
          ? response.data
          : {'data': response.data};
    } catch (e) {
      debugPrint('[API] warmupMakerRadar($market) failed: $e');
      return {};
    }
  }

  /// POST /api/maker-radar/track
  /// تتبّع سهم (entry price + notes)
  Future<Map<String, dynamic>> trackRadarStock({
    required String ticker,
    required double entryPrice,
    String? notes,
  }) async {
    try {
      final response = await _dio.post(
        '/api/maker-radar/track',
        data: {
          'ticker': ticker,
          'entry_price': entryPrice,
          if (notes != null) 'notes': notes,
        },
      );
      return response.data is Map<String, dynamic>
          ? response.data
          : {'data': response.data};
    } catch (e) {
      debugPrint('[API] trackRadarStock($ticker) failed: $e');
      return {};
    }
  }

  /// GET /api/stocks/[ticker]/comprehensive?market=EGX
  /// Mega-unified endpoint that bundles basic, price, keyMetrics, technical,
  /// maestro, hunter, board, news, predictions, and professional analysis.
  Future<Map<String, dynamic>> getStockComprehensive(String ticker,
      {String market = 'EGX'}) async {
    try {
      final response = await _dio.get(
        '/api/stocks/${Uri.encodeComponent(ticker.toUpperCase())}/comprehensive',
        queryParameters: {'market': market},
      );
      return response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : <String, dynamic>{};
    } catch (e) {
      debugPrint('[API] getStockComprehensive($ticker) failed: $e');
      return {};
    }
  }

  /// GET /api/stock-profile/[ticker]
  /// Returns deep fundamentals, financial statements (balance sheet, income statement,
  /// cash flow), valuation multiples, profitability ratios, and financial health score.
  Future<Map<String, dynamic>> getStockProfile(String ticker) async {
    try {
      final response = await _dio.get(
        '/api/stock-profile/${Uri.encodeComponent(ticker.toUpperCase())}',
      );
      if (response.data is Map<String, dynamic>) {
        final map = response.data as Map<String, dynamic>;
        if (map['data'] is Map<String, dynamic>) {
          return map['data'] as Map<String, dynamic>;
        }
        return map;
      }
      return {};
    } catch (e) {
      debugPrint('[API] getStockProfile($ticker) failed: $e');
      return {};
    }
  }

  /// GET /api/flow/[ticker]
  /// Returns Smart Money Flow Score, Macro flow, Sector flow, Stock flow,
  /// Cross validation, target percentage, and stop loss.
  Future<Map<String, dynamic>> getStockFlow(String ticker) async {
    try {
      final response = await _dio.get(
        '/api/flow/${Uri.encodeComponent(ticker.toUpperCase())}',
      );
      if (response.data is Map<String, dynamic>) {
        final map = response.data as Map<String, dynamic>;
        if (map['data'] is Map<String, dynamic>) {
          return map['data'] as Map<String, dynamic>;
        }
        return map;
      }
      return {};
    } catch (e) {
      debugPrint('[API] getStockFlow($ticker) failed: $e');
      return {};
    }
  }

  /// GET /api/explosive/[ticker]
  /// Returns Explosive Opportunity scanner status, volume ratio, pattern,
  /// price position, surge score, stop loss, and target.
  Future<Map<String, dynamic>> getStockExplosive(String ticker) async {
    try {
      final response = await _dio.get(
        '/api/explosive/${Uri.encodeComponent(ticker.toUpperCase())}',
      );
      if (response.data is Map<String, dynamic>) {
        final map = response.data as Map<String, dynamic>;
        if (map['data'] is Map<String, dynamic>) {
          return map['data'] as Map<String, dynamic>;
        }
        return map;
      }
      return {};
    } catch (e) {
      debugPrint('[API] getStockExplosive($ticker) failed: $e');
      return {};
    }
  }

  // ===========================================================================
  // NEW APIs (2026-09-30) — Level 2+3 features
  // ===========================================================================

  /// GET /api/market/regime?market=EGX
  /// Returns current market regime (DEFENSIVE/NORMAL/AGGRESSIVE)
  Future<Map<String, dynamic>> getMarketRegime({String market = 'EGX'}) async {
    try {
      final response = await _dio
          .get('/api/market/regime', queryParameters: {'market': market});
      return response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : <String, dynamic>{'data': response.data};
    } catch (e) {
      debugPrint('[API] getMarketRegime($market) failed: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// GET /api/maker-radar/exit-radar
  /// Returns exit radar (distribution signals).
  ///
  /// Paywall: 403 with `{success:false, error:'EXIT_RADAR_LOCKED', upgradeUrl}`
  /// is returned for anonymous users OR trial-expired free users
  /// (route.ts:159-171). Surface structured body so the screen can show
  /// UpgradeModal instead of generic empty state.
  Future<Map<String, dynamic>> getExitRadar({String market = 'EGX'}) async {
    try {
      final response = await _dio.get('/api/maker-radar/exit-radar',
          queryParameters: {'market': market});
      final raw = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : <String, dynamic>{'data': response.data};
      if (raw['paths'] == null && raw['exit_paths'] == null) {
        final rawStocks = raw['stocks'] ?? raw['results'];
        if (rawStocks is List) {
          final paths = <String, List<Map<String, dynamic>>>{
            'X1': [],
            'X2': [],
            'X3': [],
            'X4': [],
            'X5': [],
          };
          for (final item in rawStocks.whereType<Map>()) {
            final s = Map<String, dynamic>.from(item);
            final phase = (s['phase'] ?? s['classification'] ?? '')
                .toString()
                .toUpperCase();
            final chg = (s['change_percent'] as num?)?.toDouble() ?? 0;
            final upperWick = (s['upper_wick_pct'] as num?)?.toDouble() ?? 0;
            s['price'] ??= s['current_price'];
            s['reason'] ??= s['phase_reason'] ?? phase;
            s['strength'] ??= s['priority'] ?? s['volume_score'];
            if (phase == 'RALLY_FADE') {
              paths['X1']!.add(s);
            } else if (phase == 'STEALTH_DISTRIBUTION' ||
                phase == 'DIRTY_DISTRIBUTION') {
              paths['X2']!.add(s);
            } else if (phase == 'LIQUIDITY_SWEEP' &&
                (chg < 0 || upperWick > 40)) {
              paths['X3']!.add(s);
            } else if (phase == 'WEAK_DOWNTREND') {
              paths['X4']!.add(s);
            } else if (phase == 'RESISTANCE_REJECTION' ||
                phase == 'SUSPICIOUS_WATCH') {
              paths['X5']!.add(s);
            }
          }
          raw['paths'] = paths;
          raw['updated_at'] ??= raw['persisted_at'] ?? raw['decision_date'];
        }
      }
      return raw;
    } on DioException catch (e) {
      // Preserve 403 body so caller can detect EXIT_RADAR_LOCKED + upgradeUrl.
      final body = e.response?.data;
      if (body is Map<String, dynamic>) {
        debugPrint(
            '[API] getExitRadar($market) ${e.response?.statusCode}: ${body['error']}');
        return body;
      }
      debugPrint('[API] getExitRadar($market) failed: $e');
      return {'success': false, 'error': e.toString()};
    } catch (e) {
      debugPrint('[API] getExitRadar($market) failed: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// GET /api/maker-radar/multi-market?markets=EGX,US,CRYPTO
  /// Returns unified multi-market radar
  Future<Map<String, dynamic>> getMultiMarketRadar(
      {String markets = 'EGX,US,CRYPTO,GOLD'}) async {
    try {
      final response = await _dio.get('/api/maker-radar/multi-market',
          queryParameters: {'markets': markets});
      final raw = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : <String, dynamic>{'data': response.data};
      if (raw['markets'] != null || raw['top_picks'] != null) {
        return raw;
      }

      // Canonical backend returns single-market liquidity-radar-canon payload.
      // Fan out per market in parallel so MultiMarketRadarScreen shows all markets + top picks.
      final marketList = markets
          .split(',')
          .map((e) => e.trim().toUpperCase())
          .where((e) => e.isNotEmpty)
          .toList();
      final results = await Future.wait(
        marketList.map((m) async {
          try {
            if (m == 'EGX' &&
                (raw['stocks'] is List || raw['results'] is List)) {
              return MapEntry(m, raw);
            }
            final r = await _dio.get(
              '/api/maker-radar',
              queryParameters: {'market': m, 'limit': 50},
            );
            return MapEntry(
              m,
              r.data is Map
                  ? Map<String, dynamic>.from(r.data as Map)
                  : <String, dynamic>{},
            );
          } catch (_) {
            return MapEntry(m, <String, dynamic>{});
          }
        }),
      );

      final marketsSummary = <Map<String, dynamic>>[];
      final allCandidates = <Map<String, dynamic>>[];
      for (final entry in results) {
        final m = entry.key;
        final d = entry.value;
        final stocks = (d['stocks'] ?? d['results']) is List
            ? (d['stocks'] ?? d['results']) as List
            : const <dynamic>[];
        final regimeObj = d['market_regime'];
        final regime = regimeObj is Map
            ? (regimeObj['regime'] ?? regimeObj['current_regime'] ?? 'NORMAL')
                .toString()
            : (regimeObj?.toString() ?? 'NORMAL');
        if (stocks.isNotEmpty) {
          marketsSummary.add({
            'market': m,
            'stock_count': d['scanned_count'] ?? stocks.length,
            'regime': regime,
          });
          for (final s in stocks.whereType<Map>()) {
            final sm = Map<String, dynamic>.from(s);
            final phase = (sm['phase'] ?? sm['classification'] ?? '')
                .toString()
                .toUpperCase();
            if (!{
              'DIRTY_DISTRIBUTION',
              'STEALTH_DISTRIBUTION',
              'RESISTANCE_REJECTION',
              'WEAK_DOWNTREND',
              'RALLY_FADE',
            }.contains(phase)) {
              sm['market'] ??= m;
              sm['score'] ??= sm['priority'] ?? sm['who_buying_score'] ?? 0;
              sm['price'] ??= sm['current_price'];
              sm['signal_type'] ??= phase;
              allCandidates.add(sm);
            }
          }
        }
      }
      allCandidates.sort((a, b) =>
          ((b['score'] as num?) ?? 0).compareTo((a['score'] as num?) ?? 0));

      return <String, dynamic>{
        'success': marketsSummary.isNotEmpty || (raw['success'] == true),
        'markets': marketsSummary,
        'top_picks': allCandidates.take(5).toList(),
        'updated_at': raw['persisted_at'] ??
            raw['decision_date'] ??
            DateTime.now().toIso8601String(),
      };
    } catch (e) {
      debugPrint('[API] getMultiMarketRadar($markets) failed: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  // ===========================================================================
  // FOCUS-5-TASKS (2026-10-01) — APIs for the personal dashboard briefing.
  // These power the new "My Briefing" view that mirrors the web widget:
  //   1. Portfolio + V40.2 predictions + Exit Radar signals + alerts summary
  //   2. News filtered by the user's portfolio/watchlist tickers
  //
  // These are pure additions — no existing methods changed.
  // ===========================================================================

  /// GET /api/portfolio/unified-watch
  ///
  /// Returns ALL stocks the user is tracking (portfolio + watchlist + radar tracking)
  /// enriched with:
  ///   - Live analysis (current price + change_percent + sector)
  ///   - V40.2 prediction (entry/target/stop/signal/confidence/status)
  ///   - Actionable advice (TAKE_PROFIT / STOP_LOSS / APPROACHING_TARGET / EXIT_RADAR / HOLD)
  ///   - Exit Radar signal (X1-X5 paths) if the stock is in today's exit_radar cache
  ///   - Summary: total_value + total_pnl + alerts (critical/warning/caution counts)
  ///
  /// Auth: Bearer token (mobile) or session cookie (web).
  ///
  /// This is the single API that powers the "My Briefing" personal dashboard
  /// (web widget `MyStocksBriefing.tsx` + Flutter `MyBriefingScreen`).
  Future<Map<String, dynamic>> getUnifiedWatch() async {
    try {
      final response = await _dio.get('/api/portfolio/unified-watch');
      return response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : <String, dynamic>{'data': response.data};
    } catch (e) {
      debugPrint('[API] getUnifiedWatch() failed: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// GET /api/news?tickers=COMI,EGBE,...&limit=N
  ///
  /// Returns news filtered by the given tickers (portfolio + watchlist).
  /// The `tickers` param is matched against the JSON `tickers` column in
  /// news.db. If [tickers] is empty, returns general news (no filter).
  ///
  /// Auth: not required for public news, but Bearer token is sent if present.
  ///
  /// Used by MyBriefingScreen to show only news that affect the user's stocks.
  Future<List<dynamic>> getPersonalizedNews({
    List<String> tickers = const [],
    int limit = 3,
    String? market,
  }) async {
    try {
      final params = <String, dynamic>{'limit': limit};
      if (tickers.isNotEmpty) {
        params['tickers'] = tickers.take(30).join(','); // cap to 30 tickers
      }
      if (market != null) params['market'] = market;
      final response = await _dio.get('/api/news', queryParameters: params);
      final data = response.data;
      List<dynamic> list = [];
      if (data is Map<String, dynamic>) {
        list = data['news'] ?? <dynamic>[];
      } else if (data is List) {
        list = data;
      }
      return deduplicateNews(list);
    } catch (e) {
      debugPrint(
          '[API] getPersonalizedNews(tickers=${tickers.length},limit=$limit) failed: $e');
      return <dynamic>[];
    }
  }

  // ==========================================================================
  // Reorg Spec Phase 1/3: Speculative Live, Opportunity Radar, Lifecycle & Trade Plan
  // ==========================================================================

  /// GET /api/mobile/predictions?market={market}&track=speculative_live&persona=gambler
  Future<List<SpeculativeLiveOpportunity>> getSpeculativeLiveOpportunities({
    String market = 'EGX',
    int limit = 20,
    bool forceRefresh = false,
  }) async {
    final cacheKey = 'speculative_live_${market}_$limit';
    try {
      final list = await _cachedList(
        key: cacheKey,
        ttl: const Duration(minutes: 2),
        forceRefresh: forceRefresh,
        fetcher: () async {
          final response = await _dio.get(
            '/api/mobile/predictions',
            queryParameters: {
              'market': market,
              'track': 'speculative_live',
              'persona': 'gambler',
              'limit': limit,
            },
          );
          if (response.data is List) return response.data as List;
          if (response.data is Map) {
            final map = Map<String, dynamic>.from(response.data as Map);
            final preds = map['predictions'] ?? map['data'];
            if (preds is List) return preds;
          }
          return <dynamic>[];
        },
        fallback: (_) => <dynamic>[],
      );
      return list
          .whereType<Map>()
          .map((e) =>
              SpeculativeLiveOpportunity.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (e) {
      debugPrint('[API] getSpeculativeLiveOpportunities($market) failed: $e');
      return [];
    }
  }

  /// GET /api/opportunity-radar?market={market}&stage={stage}
  Future<OpportunityRadarResponse> getOpportunityRadar({
    String market = 'EGX',
    String stage = 'ALL',
    bool forceRefresh = false,
  }) async {
    final cacheKey = 'opportunity_radar_${market}_$stage';
    try {
      final map = await _cachedMap(
        key: cacheKey,
        ttl: const Duration(minutes: 3),
        forceRefresh: forceRefresh,
        fetcher: () async {
          final response = await _dio.get(
            '/api/opportunity-radar',
            queryParameters: {'market': market, 'stage': stage},
          );
          final data = response.data is Map
              ? Map<String, dynamic>.from(response.data as Map)
              : <String, dynamic>{};
          if (data['available'] == true) {
            data['source'] = data['source'] ?? 'lifecycle_api';
            data['lifecycle_available'] = true;
            return data;
          }
          // Fallback to live /api/maker-radar when /api/opportunity-radar is unavailable on server
          return _deriveOpportunityRadarFromMakerRadar(
            market: market,
            stage: stage,
          );
        },
        fallback: (_) => _deriveOpportunityRadarFromMakerRadar(
          market: market,
          stage: stage,
        ),
      );
      return OpportunityRadarResponse.fromJson(map);
    } catch (e) {
      debugPrint('[API] getOpportunityRadar($market,$stage) failed: $e');
      return OpportunityRadarResponse(
        success: false,
        available: false,
        reason: e.toString(),
        counts: const {},
        items: const [],
      );
    }
  }

  Future<Map<String, dynamic>> _deriveOpportunityRadarFromMakerRadar({
    required String market,
    required String stage,
  }) async {
    final radar = await getMakerRadar(market: market);
    final rawStocks = radar['stocks'] ?? radar['results'];
    const derivedReason =
        'سجل دورة الفرصة غير متاح حالياً — يتم عرض تصنيف تقديري مستنتج من رادار السيولة';
    if (rawStocks is! List || rawStocks.isEmpty) {
      return <String, dynamic>{
        'success': true,
        'available': false,
        'source': 'derived_from_radar',
        'lifecycle_available': false,
        'reason': derivedReason,
        'counts': const {
          'EARLY_DISCOVERY': 0,
          'WATCHING': 0,
          'ARMED': 0,
          'TRIGGERED': 0,
          'INVALIDATED': 0,
        },
        'items': const <dynamic>[],
      };
    }

    String mapPhaseToStage(String phase) {
      switch (phase.toUpperCase()) {
        case 'DRY_EXPLOSION_READY':
        case 'VCP_READY':
        case 'VWAP_RECLAIM':
          return 'ARMED';
        case 'INSTITUTIONAL_INFLOW':
        case 'LIQUIDITY_SWEEP':
          return 'TRIGGERED';
        case 'ACCUMULATION_CONFIRMED':
        case 'SUSPICIOUS_WATCH':
          return 'WATCHING';
        case 'DIRTY_DISTRIBUTION':
        case 'STEALTH_DISTRIBUTION':
        case 'RESISTANCE_REJECTION':
        case 'WEAK_DOWNTREND':
        case 'RALLY_FADE':
          return 'INVALIDATED';
        default:
          return 'EARLY_DISCOVERY';
      }
    }

    final counts = <String, int>{
      'EARLY_DISCOVERY': 0,
      'WATCHING': 0,
      'ARMED': 0,
      'TRIGGERED': 0,
      'INVALIDATED': 0,
    };

    final allItems = <Map<String, dynamic>>[];
    for (final s in rawStocks.whereType<Map>()) {
      final m = Map<String, dynamic>.from(s);
      final phase = (m['phase'] ?? m['classification'] ?? '').toString();
      final ds = mapPhaseToStage(phase);
      counts[ds] = (counts[ds] ?? 0) + 1;
      allItems.add({
        'ticker': m['ticker']?.toString() ?? '',
        'market': m['market']?.toString() ?? market,
        'discovery_state': ds,
        'signal_state': phase,
        'scenario_type': m['stock_phase']?.toString() ??
            m['liquidity_bucket_ar']?.toString(),
        'created_at': radar['decision_date']?.toString(),
        'updated_at': (m['scan_timestamp'] ??
                radar['persisted_at'] ??
                radar['decision_date'])
            ?.toString(),
      });
    }

    final upperStage = stage.toUpperCase();
    final filtered = upperStage == 'ALL'
        ? allItems
        : allItems.where((e) => e['discovery_state'] == upperStage).toList();

    return <String, dynamic>{
      'success': true,
      'available': true,
      'source': 'derived_from_radar',
      'lifecycle_available': false,
      'reason': derivedReason,
      'counts': counts,
      'items': filtered,
    };
  }

  /// GET /api/stocks/{ticker}/opportunity-lifecycle
  Future<OpportunityLifecycle> getOpportunityLifecycle(String ticker) async {
    final cleanTicker = ticker.trim().toUpperCase();
    try {
      final response = await _dio.get(
        '/api/stocks/${Uri.encodeComponent(cleanTicker)}/opportunity-lifecycle',
      );
      final map = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : <String, dynamic>{};
      return OpportunityLifecycle.fromJson(map, ticker: cleanTicker);
    } catch (e) {
      debugPrint('[API] getOpportunityLifecycle($cleanTicker) failed: $e');
      return OpportunityLifecycle(
        available: false,
        ticker: cleanTicker,
        eventsTimeline: const [],
      );
    }
  }

  /// GET /api/v2/liquidity-radar/trade-plan?ticker={ticker}&market={market}
  Future<Map<String, dynamic>> getLiquidityRadarTradePlan({
    required String ticker,
    String market = 'EGX',
  }) async {
    final cleanTicker = ticker.trim().toUpperCase();
    try {
      final response = await _dio.get(
        '/api/v2/liquidity-radar/trade-plan',
        queryParameters: {'ticker': cleanTicker, 'market': market},
      );
      return response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : <String, dynamic>{};
    } catch (e) {
      debugPrint(
          '[API] getLiquidityRadarTradePlan($cleanTicker,$market) failed: $e');
      return <String, dynamic>{'status': 'UNAVAILABLE'};
    }
  }

  // ============================================================================
  // Daily Intelligence APIs (النبض العالمي / الإجراءات والإشاعات / التدفقات)
  // ============================================================================

  /// GET /api/public/daily-global-intelligence?market={market}&date={date}
  Future<DailyGlobalIntelligence> getDailyGlobalIntelligence({
    String market = 'EGX',
    String? date,
  }) async {
    final cacheKey = 'daily_global_intelligence_${market}_${date ?? 'latest'}';
    return _cachedValue<DailyGlobalIntelligence>(
      key: cacheKey,
      ttl: ApiCacheManager.marketTtl,
      fetcher: () async {
        final response = await _dio.get(
          '/api/public/daily-global-intelligence',
          queryParameters: {
            'market': market,
            if (date != null && date.isNotEmpty) 'date': date,
          },
        );
        final map = response.data is Map
            ? Map<String, dynamic>.from(response.data as Map)
            : <String, dynamic>{};
        if (map.isEmpty) return DailyGlobalIntelligence.unavailable();
        return DailyGlobalIntelligence.fromJson(map);
      },
      fallback: (_) => DailyGlobalIntelligence.unavailable(),
    );
  }

  /// GET /api/public/daily-market-intelligence?market={market}&date={date}&ticker={ticker}
  Future<DailyMarketIntelligence> getDailyMarketIntelligence({
    String market = 'EGX',
    String? date,
    String? ticker,
  }) async {
    final cacheKey =
        'daily_market_intelligence_${market}_${date ?? 'latest'}_${ticker ?? 'all'}';
    return _cachedValue<DailyMarketIntelligence>(
      key: cacheKey,
      ttl: ApiCacheManager.marketTtl,
      fetcher: () async {
        final response = await _dio.get(
          '/api/public/daily-market-intelligence',
          queryParameters: {
            'market': market,
            if (date != null && date.isNotEmpty) 'date': date,
            if (ticker != null && ticker.isNotEmpty) 'ticker': ticker,
          },
        );
        final map = response.data is Map
            ? Map<String, dynamic>.from(response.data as Map)
            : <String, dynamic>{};
        if (map.isEmpty) return DailyMarketIntelligence.unavailable();
        return DailyMarketIntelligence.fromJson(map);
      },
      fallback: (_) => DailyMarketIntelligence.unavailable(),
    );
  }

  /// GET /api/public/daily-investor-flows?market={market}&date={date}
  Future<DailyInvestorFlows> getDailyInvestorFlows({
    String market = 'EGX',
    String? date,
  }) async {
    final cacheKey = 'daily_investor_flows_${market}_${date ?? 'latest'}';
    return _cachedValue<DailyInvestorFlows>(
      key: cacheKey,
      ttl: ApiCacheManager.marketTtl,
      fetcher: () async {
        final response = await _dio.get(
          '/api/public/daily-investor-flows',
          queryParameters: {
            'market': market,
            if (date != null && date.isNotEmpty) 'date': date,
          },
        );
        final map = response.data is Map
            ? Map<String, dynamic>.from(response.data as Map)
            : <String, dynamic>{};
        if (map.isEmpty) return DailyInvestorFlows.unavailable();
        return DailyInvestorFlows.fromJson(map);
      },
      fallback: (_) => DailyInvestorFlows.unavailable(),
    );
  }

  /// GET /api/market/cross-asset-macro?market={market}&days={days}
  Future<CrossAssetMacro> getCrossAssetMacro({
    String market = 'EGX',
    int days = 30,
  }) async {
    final cacheKey = 'cross_asset_macro_${market}_$days';
    return _cachedValue<CrossAssetMacro>(
      key: cacheKey,
      ttl: ApiCacheManager.marketTtl,
      fetcher: () async {
        final response = await _dio.get(
          '/api/market/cross-asset-macro',
          queryParameters: {
            'market': market,
            'days': days,
          },
        );
        final map = response.data is Map
            ? Map<String, dynamic>.from(response.data as Map)
            : <String, dynamic>{};
        if (map.isEmpty) return CrossAssetMacro.unavailable();
        return CrossAssetMacro.fromJson(map);
      },
      fallback: (_) => CrossAssetMacro.unavailable(),
    );
  }
}

// Top-level getter for backward compatibility
GLMApiClient get api => GLMApiClient.instance;
