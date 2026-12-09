import 'package:flutter/foundation.dart';

import '../../core/constants/stocks_catalog.dart';
import '../../core/money/money.dart';
import '../../domain/models/holding.dart';
import '../../domain/models/order.dart';
import '../services/market_feed.dart';
import '../services/storage_service.dart';

enum HoldingsSortField { pnl, symbol, currentValue }

class OrderValidationResult {
  const OrderValidationResult._({
    required this.isValid,
    this.quantity,
    this.estimatedValue,
    this.errorMessage,
  });

  factory OrderValidationResult.valid({
    required int quantity,
    required Money estimatedValue,
  }) {
    return OrderValidationResult._(
      isValid: true,
      quantity: quantity,
      estimatedValue: estimatedValue,
    );
  }

  factory OrderValidationResult.invalid(
    String message, {
    int? quantity,
    Money? estimatedValue,
  }) {
    return OrderValidationResult._(
      isValid: false,
      quantity: quantity,
      estimatedValue: estimatedValue,
      errorMessage: message,
    );
  }

  final bool isValid;
  final int? quantity;
  final Money? estimatedValue;
  final String? errorMessage;
}

class OrderExecutionResult {
  const OrderExecutionResult._({
    required this.success,
    this.order,
    this.errorMessage,
  });

  factory OrderExecutionResult.success(TradeOrder order) =>
      OrderExecutionResult._(success: true, order: order);

  factory OrderExecutionResult.failure(String message) =>
      OrderExecutionResult._(success: false, errorMessage: message);

  final bool success;
  final TradeOrder? order;
  final String? errorMessage;
}

class PortfolioSummary {
  const PortfolioSummary({
    required this.totalInvested,
    required this.totalCurrentValue,
    required this.totalPnl,
    required this.totalPnlPercent,
  });

  static const PortfolioSummary empty = PortfolioSummary(
    totalInvested: Money.zero,
    totalCurrentValue: Money.zero,
    totalPnl: Money.zero,
    totalPnlPercent: 0.0,
  );

  final Money totalInvested;
  final Money totalCurrentValue;
  final Money totalPnl;
  final double totalPnlPercent;
}

/// Manages wallet balance, holdings, order validation/execution, and order history.
class PortfolioStore extends ChangeNotifier {
  PortfolioStore(this._storage, this._marketFeed) {
    _loadInitial();
  }

  /// ₹5,00,000.00 default paper-trading balance.
  static const Money defaultInitialBalance = Money(50000000);

  final StorageService _storage;
  final MarketFeed _marketFeed;

  late Money _walletBalance;
  final Map<String, Holding> _holdings = {};
  late List<TradeOrder> _orders;
  int _orderCounter = 0;

  Money get walletBalance => _walletBalance;

  List<Holding> get holdings => List.unmodifiable(_holdings.values);

  List<TradeOrder> get orders => List.unmodifiable(_orders);

  Holding? holdingFor(String symbol) => _holdings[symbol];

  int heldQuantity(String symbol) => _holdings[symbol]?.quantity ?? 0;

  void _loadInitial() {
    final savedBalance = _storage.loadWalletPaise();
    _walletBalance = savedBalance != null
        ? Money.fromPaise(savedBalance)
        : defaultInitialBalance;
    if (savedBalance == null) {
      _storage.saveWalletPaise(_walletBalance.paise);
    }

    final savedHoldings = _storage.loadHoldings();
    _holdings.clear();
    for (final h in savedHoldings) {
      if (StocksCatalog.bySymbol.containsKey(h.symbol) && h.quantity > 0) {
        _holdings[h.symbol] = h;
      }
    }

    _orders = _storage.loadOrders();
  }

  /// Validates [rawQuantity] against integer rules, wallet balance (Buy),
  /// and held quantity (Sell) using [ltp].
  OrderValidationResult validateOrder({
    required String symbol,
    required OrderSide side,
    required String rawQuantity,
    required Money ltp,
  }) {
    if (!StocksCatalog.bySymbol.containsKey(symbol)) {
      return OrderValidationResult.invalid('Unknown stock symbol.');
    }

    final trimmed = rawQuantity.trim();
    if (trimmed.isEmpty) {
      return OrderValidationResult.invalid('Enter a quantity to continue.');
    }

    if (trimmed.contains('.')) {
      return OrderValidationResult.invalid(
        'Fractional shares are not allowed. Enter a whole number.',
      );
    }

    final qty = int.tryParse(trimmed);
    if (qty == null) {
      return OrderValidationResult.invalid('Enter a valid whole number.');
    }

    if (qty <= 0) {
      return OrderValidationResult.invalid(
        'Quantity must be greater than 0.',
      );
    }

    if (qty > 1000000) {
      return OrderValidationResult.invalid(
        'Maximum 10,00,000 shares per order.',
      );
    }

    final totalValue = ltp * qty;

    if (side == OrderSide.buy) {
      if (totalValue > _walletBalance) {
        final shortfall = totalValue - _walletBalance;
        return OrderValidationResult.invalid(
          'Insufficient balance (short by ${shortfall.format()}).',
          quantity: qty,
          estimatedValue: totalValue,
        );
      }
    } else {
      final held = heldQuantity(symbol);
      if (held == 0) {
        return OrderValidationResult.invalid(
          'You do not hold any $symbol shares to sell.',
          quantity: qty,
          estimatedValue: totalValue,
        );
      }
      if (qty > held) {
        return OrderValidationResult.invalid(
          'Insufficient holdings: you hold $held share${held == 1 ? '' : 's'}.',
          quantity: qty,
          estimatedValue: totalValue,
        );
      }
    }

    return OrderValidationResult.valid(
      quantity: qty,
      estimatedValue: totalValue,
    );
  }

  /// Executes a market order at the exact live LTP at submission time.
  Future<OrderExecutionResult> placeOrder({
    required String symbol,
    required OrderSide side,
    required String rawQuantity,
  }) async {
    final ltp = _marketFeed.quote(symbol).ltp;
    final validation = validateOrder(
      symbol: symbol,
      side: side,
      rawQuantity: rawQuantity,
      ltp: ltp,
    );

    if (!validation.isValid) {
      return OrderExecutionResult.failure(
        validation.errorMessage ?? 'Invalid order.',
      );
    }

    final qty = validation.quantity!;
    final totalValue = ltp * qty;

    if (side == OrderSide.buy) {
      _walletBalance = _walletBalance - totalValue;
      final existing = _holdings[symbol];
      if (existing == null) {
        _holdings[symbol] = Holding(
          symbol: symbol,
          quantity: qty,
          invested: totalValue,
        );
      } else {
        _holdings[symbol] = Holding(
          symbol: symbol,
          quantity: existing.quantity + qty,
          invested: existing.invested + totalValue,
        );
      }
    } else {
      final existing = _holdings[symbol]!;
      _walletBalance = _walletBalance + totalValue;
      if (qty == existing.quantity) {
        _holdings.remove(symbol);
      } else {
        final soldCost = existing.invested.proportionalShare(
          qty,
          existing.quantity,
        );
        _holdings[symbol] = Holding(
          symbol: symbol,
          quantity: existing.quantity - qty,
          invested: existing.invested - soldCost,
        );
      }
    }

    _orderCounter += 1;
    final now = DateTime.now();
    final order = TradeOrder(
      id: 'ORD-${now.millisecondsSinceEpoch}-$_orderCounter',
      symbol: symbol,
      side: side,
      quantity: qty,
      executionPrice: ltp,
      totalValue: totalValue,
      executedAt: now,
    );
    _orders = [order, ..._orders];

    notifyListeners();
    await _persistAll();
    return OrderExecutionResult.success(order);
  }

  /// Exact sum of all individual holding rows at the current live quotes.
  PortfolioSummary computeSummary() {
    if (_holdings.isEmpty) return PortfolioSummary.empty;

    var totalInvested = Money.zero;
    var totalCurrentValue = Money.zero;

    for (final holding in _holdings.values) {
      final ltp = _marketFeed.quote(holding.symbol).ltp;
      totalInvested += holding.invested;
      totalCurrentValue += holding.currentValueAt(ltp);
    }

    final totalPnl = totalCurrentValue - totalInvested;
    final totalPnlPercent = Money.percentOf(totalPnl, totalInvested);

    return PortfolioSummary(
      totalInvested: totalInvested,
      totalCurrentValue: totalCurrentValue,
      totalPnl: totalPnl,
      totalPnlPercent: totalPnlPercent,
    );
  }

  /// Returns holdings sorted by [field] and [ascending] direction.
  List<Holding> sortedHoldings({
    required HoldingsSortField field,
    required bool ascending,
  }) {
    final list = _holdings.values.toList();
    if (list.length <= 1) return list;

    final quotes = {
      for (final h in list) h.symbol: _marketFeed.quote(h.symbol).ltp,
    };

    list.sort((a, b) {
      int cmp;
      switch (field) {
        case HoldingsSortField.pnl:
          cmp = a.pnlAt(quotes[a.symbol]!).compareTo(b.pnlAt(quotes[b.symbol]!));
        case HoldingsSortField.currentValue:
          cmp = a
              .currentValueAt(quotes[a.symbol]!)
              .compareTo(b.currentValueAt(quotes[b.symbol]!));
        case HoldingsSortField.symbol:
          cmp = a.symbol.compareTo(b.symbol);
      }
      if (!ascending) cmp = -cmp;
      if (cmp != 0) return cmp;
      return a.symbol.compareTo(b.symbol);
    });
    return list;
  }

  Future<void> resetDemoAccount() async {
    _walletBalance = defaultInitialBalance;
    _holdings.clear();
    _orders = [];
    notifyListeners();
    await _persistAll();
  }

  Future<void> _persistAll() {
    return Future.wait([
      _storage.saveWalletPaise(_walletBalance.paise),
      _storage.saveHoldings(_holdings.values.toList()),
      _storage.saveOrders(_orders),
    ]);
  }
}
