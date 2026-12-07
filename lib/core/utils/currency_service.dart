import 'package:dio/dio.dart';

import '../storage/snapshot_cache.dart';
import 'formatters.dart';

/// Fetches and caches USD-based foreign exchange rates (`api.frankfurter.dev`)
/// with safe offline fallback rates so asset summaries never fail offline.
class CurrencyService {
  CurrencyService(this._cache, [Dio? dio])
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 6),
              receiveTimeout: const Duration(seconds: 6),
            ),
          );

  final SnapshotCache _cache;
  final Dio _dio;

  static const Map<String, double> fallbackUsdRates = {
    'USD': 1.0,
    'CNY': 7.20,
    'EUR': 0.92,
    'GBP': 0.79,
    'HKD': 7.78,
    'JPY': 152.0,
    'SGD': 1.34,
    'TWD': 32.2,
    'CAD': 1.38,
    'AUD': 1.53,
    'KRW': 1380.0,
    'RUB': 92.0,
  };

  Future<Map<String, double>> getUsdRates({bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final cached = _cache.loadFxRates();
      if (cached != null && cached.isNotEmpty) {
        return {...fallbackUsdRates, ...cached, 'USD': 1.0};
      }
    }
    try {
      final res = await _dio.get<dynamic>(
        'https://api.frankfurter.dev/v2/rates?base=USD',
      );
      final parsed = <String, double>{'USD': 1.0};
      if (res.data is List) {
        for (final item in res.data as List) {
          if (item is Map && item['quote'] != null && item['rate'] is num) {
            parsed[item['quote'].toString().toUpperCase()] =
                (item['rate'] as num).toDouble();
          }
        }
      } else if (res.data is Map && (res.data as Map)['rates'] is Map) {
        for (final e in ((res.data as Map)['rates'] as Map).entries) {
          if (e.value is num) {
            parsed[e.key.toString().toUpperCase()] = (e.value as num).toDouble();
          }
        }
      }
      if (parsed.length > 1) {
        await _cache.saveFxRates(parsed);
        return {...fallbackUsdRates, ...parsed};
      }
    } catch (_) {
      // Fall through to cached or static fallback
    }
    return fallbackUsdRates;
  }

  /// Converts [amount] from [fromRaw] (symbol or ISO) into [toCode].
  static double convert(
    double amount, {
    required String fromRaw,
    required String toCode,
    required Map<String, double> usdRates,
  }) {
    if (amount == 0) return 0;
    final from = KomariFormatters.normalizeCurrencyCode(fromRaw);
    final to = KomariFormatters.normalizeCurrencyCode(toCode);
    if (from == to) return amount;
    final fromRate = usdRates[from] ?? fallbackUsdRates[from];
    final toRate = usdRates[to] ?? fallbackUsdRates[to];
    if (fromRate == null || toRate == null || fromRate <= 0) return amount;
    final inUsd = amount / fromRate;
    return inUsd * toRate;
  }
}
