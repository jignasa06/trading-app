import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/holding.dart';
import '../../domain/models/order.dart';
import '../../domain/models/watchlist.dart';

/// Persistence layer backed by [SharedPreferences] for watchlists, wallet,
/// holdings, and order history.
class StorageService {
  StorageService(this._prefs);

  final SharedPreferences _prefs;

  static const String _watchlistsKey = 'zero21_watchlists_v1';
  static const String _activeWatchlistIdKey = 'zero21_active_watchlist_id_v1';
  static const String _walletPaiseKey = 'zero21_wallet_paise_v1';
  static const String _holdingsKey = 'zero21_holdings_v1';
  static const String _ordersKey = 'zero21_orders_v1';

  static Future<StorageService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  /// Returns `null` if watchlists have never been persisted before.
  List<Watchlist>? loadWatchlists() {
    final raw = _prefs.getString(_watchlistsKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Watchlist.fromJson)
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveWatchlists(List<Watchlist> watchlists) async {
    final encoded = jsonEncode([for (final w in watchlists) w.toJson()]);
    await _prefs.setString(_watchlistsKey, encoded);
  }

  String? loadActiveWatchlistId() => _prefs.getString(_activeWatchlistIdKey);

  Future<void> saveActiveWatchlistId(String? id) async {
    if (id == null) {
      await _prefs.remove(_activeWatchlistIdKey);
    } else {
      await _prefs.setString(_activeWatchlistIdKey, id);
    }
  }

  int? loadWalletPaise() => _prefs.getInt(_walletPaiseKey);

  Future<void> saveWalletPaise(int paise) async {
    await _prefs.setInt(_walletPaiseKey, paise);
  }

  List<Holding> loadHoldings() {
    final raw = _prefs.getString(_holdingsKey);
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Holding.fromJson)
          .where((h) => h.quantity > 0)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveHoldings(List<Holding> holdings) async {
    final encoded = jsonEncode([for (final h in holdings) h.toJson()]);
    await _prefs.setString(_holdingsKey, encoded);
  }

  List<TradeOrder> loadOrders() {
    final raw = _prefs.getString(_ordersKey);
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(TradeOrder.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveOrders(List<TradeOrder> orders) async {
    final encoded = jsonEncode([for (final o in orders) o.toJson()]);
    await _prefs.setString(_ordersKey, encoded);
  }
}
