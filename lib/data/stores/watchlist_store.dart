import 'package:flutter/foundation.dart';

import '../../core/constants/stocks_catalog.dart';
import '../../domain/models/watchlist.dart';
import '../services/storage_service.dart';

/// Manages multiple user watchlists with immediate local persistence.
class WatchlistStore extends ChangeNotifier {
  WatchlistStore(this._storage) {
    _loadInitial();
  }

  final StorageService _storage;

  late List<Watchlist> _watchlists;
  String? _activeWatchlistId;
  int _idCounter = 0;

  List<Watchlist> get watchlists => List.unmodifiable(_watchlists);
  String? get activeWatchlistId => _activeWatchlistId;

  Watchlist? get activeWatchlist {
    if (_watchlists.isEmpty) return null;
    for (final w in _watchlists) {
      if (w.id == _activeWatchlistId) return w;
    }
    return _watchlists.first;
  }

  void _loadInitial() {
    final saved = _storage.loadWatchlists();
    if (saved == null) {
      _watchlists = [
        Watchlist(
          id: 'wl_default_1',
          name: 'My Watchlist',
          symbols: const ['RELIANCE', 'TCS', 'INFY', 'HDFCBANK', 'ITC'],
        ),
        Watchlist(
          id: 'wl_default_2',
          name: 'Banking & Finance',
          symbols: const ['HDFCBANK', 'ICICIBANK', 'SBIN', 'AXISBANK'],
        ),
      ];
      _activeWatchlistId = _watchlists.first.id;
      _storage.saveWatchlists(_watchlists);
      _storage.saveActiveWatchlistId(_activeWatchlistId);
      return;
    }

    // Filter out any unknown symbols in case persisted data is stale.
    _watchlists = [
      for (final w in saved)
        w.copyWith(
          symbols: w.symbols
              .where((s) => StocksCatalog.bySymbol.containsKey(s))
              .toList(),
        ),
    ];

    final savedActiveId = _storage.loadActiveWatchlistId();
    if (_watchlists.any((w) => w.id == savedActiveId)) {
      _activeWatchlistId = savedActiveId;
    } else if (_watchlists.isNotEmpty) {
      _activeWatchlistId = _watchlists.first.id;
    } else {
      _activeWatchlistId = null;
    }
  }

  Future<void> selectWatchlist(String id) async {
    if (_activeWatchlistId == id) return;
    if (!_watchlists.any((w) => w.id == id)) return;
    _activeWatchlistId = id;
    notifyListeners();
    await _storage.saveActiveWatchlistId(id);
  }

  Future<Watchlist?> createWatchlist(String rawName) async {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return null;

    _idCounter += 1;
    final id = 'wl_${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
    final created = Watchlist(id: id, name: trimmed, symbols: const []);
    _watchlists = [..._watchlists, created];
    _activeWatchlistId = created.id;
    notifyListeners();
    await Future.wait([
      _storage.saveWatchlists(_watchlists),
      _storage.saveActiveWatchlistId(_activeWatchlistId),
    ]);
    return created;
  }

  Future<bool> renameWatchlist(String id, String rawName) async {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return false;

    final index = _watchlists.indexWhere((w) => w.id == id);
    if (index == -1) return false;

    final updated = [..._watchlists];
    updated[index] = updated[index].copyWith(name: trimmed);
    _watchlists = updated;
    notifyListeners();
    await _storage.saveWatchlists(_watchlists);
    return true;
  }

  Future<void> deleteWatchlist(String id) async {
    final updated = _watchlists.where((w) => w.id != id).toList();
    if (updated.length == _watchlists.length) return;

    _watchlists = updated;
    if (_activeWatchlistId == id) {
      _activeWatchlistId =
          _watchlists.isNotEmpty ? _watchlists.first.id : null;
    }
    notifyListeners();
    await Future.wait([
      _storage.saveWatchlists(_watchlists),
      _storage.saveActiveWatchlistId(_activeWatchlistId),
    ]);
  }

  Future<void> addStock(String watchlistId, String symbol) async {
    if (!StocksCatalog.bySymbol.containsKey(symbol)) return;
    final index = _watchlists.indexWhere((w) => w.id == watchlistId);
    if (index == -1) return;

    final current = _watchlists[index];
    if (current.symbols.contains(symbol)) return;

    final updated = [..._watchlists];
    updated[index] = current.copyWith(symbols: [...current.symbols, symbol]);
    _watchlists = updated;
    notifyListeners();
    await _storage.saveWatchlists(_watchlists);
  }

  Future<void> removeStock(String watchlistId, String symbol) async {
    final index = _watchlists.indexWhere((w) => w.id == watchlistId);
    if (index == -1) return;

    final current = _watchlists[index];
    if (!current.symbols.contains(symbol)) return;

    final updated = [..._watchlists];
    updated[index] = current.copyWith(
      symbols: current.symbols.where((s) => s != symbol).toList(),
    );
    _watchlists = updated;
    notifyListeners();
    await _storage.saveWatchlists(_watchlists);
  }

  Future<void> toggleStock(String watchlistId, String symbol) async {
    final index = _watchlists.indexWhere((w) => w.id == watchlistId);
    if (index == -1) return;

    if (_watchlists[index].symbols.contains(symbol)) {
      await removeStock(watchlistId, symbol);
    } else {
      await addStock(watchlistId, symbol);
    }
  }

  Future<void> reorderStock(
    String watchlistId,
    int oldIndex,
    int newIndex,
  ) async {
    final index = _watchlists.indexWhere((w) => w.id == watchlistId);
    if (index == -1) return;

    final symbols = [..._watchlists[index].symbols];
    if (oldIndex < 0 || oldIndex >= symbols.length) return;
    if (newIndex < 0 || newIndex >= symbols.length) return;
    if (newIndex == oldIndex) return;

    final moved = symbols.removeAt(oldIndex);
    symbols.insert(newIndex, moved);

    final updated = [..._watchlists];
    updated[index] = _watchlists[index].copyWith(symbols: symbols);
    _watchlists = updated;
    notifyListeners();
    await _storage.saveWatchlists(_watchlists);
  }
}
