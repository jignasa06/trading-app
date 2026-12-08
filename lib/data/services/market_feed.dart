import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/constants/stocks_catalog.dart';
import '../../core/money/money.dart';
import '../../domain/models/feed_speed.dart';
import '../../domain/models/stock_quote.dart';

/// Single source of live price truth for all 10 stocks across the app.
///
/// Each stock exposes an isolated [ValueNotifier<StockQuote>] so UI widgets
/// subscribed to one symbol never rebuild when other symbols tick.
class MarketFeed {
  MarketFeed({
    FeedSpeed initialSpeed = FeedSpeed.normal,
    Random? random,
    bool autoStart = true,
  })  : _random = random ?? Random(),
        _speedNotifier = ValueNotifier<FeedSpeed>(initialSpeed) {
    final now = DateTime.now();
    for (final stock in StocksCatalog.all) {
      _notifiers[stock.symbol] = ValueNotifier<StockQuote>(
        StockQuote(
          symbol: stock.symbol,
          ltp: stock.startingPrice,
          previousClose: stock.startingPrice,
          lastDirection: TickDirection.neutral,
          tickSeq: 0,
          updatedAt: now,
        ),
      );
    }
    _symbols = StocksCatalog.symbols;
    if (autoStart && initialSpeed != FeedSpeed.paused) {
      _restartTimer();
    }
  }

  final Random _random;
  final Map<String, ValueNotifier<StockQuote>> _notifiers = {};
  final ValueNotifier<int> _batchTickNotifier = ValueNotifier<int>(0);
  final ValueNotifier<FeedSpeed> _speedNotifier;
  late final List<String> _symbols;

  Timer? _timer;
  int _roundRobinIndex = 0;
  bool _disposed = false;

  ValueListenable<StockQuote> quoteListenable(String symbol) {
    final notifier = _notifiers[symbol];
    if (notifier == null) {
      throw ArgumentError.value(symbol, 'symbol', 'Unknown stock symbol');
    }
    return notifier;
  }

  StockQuote quote(String symbol) => quoteListenable(symbol).value;

  /// Increments once per emitted batch; useful for aggregate summaries.
  ValueListenable<int> get batchTickListenable => _batchTickNotifier;

  ValueListenable<FeedSpeed> get speedListenable => _speedNotifier;
  FeedSpeed get speed => _speedNotifier.value;

  void setSpeed(FeedSpeed newSpeed) {
    if (_disposed || _speedNotifier.value == newSpeed) return;
    _speedNotifier.value = newSpeed;
    _restartTimer();
  }

  /// Emits an explicit tick for [symbol] by [deltaPaise] (for deterministic tests).
  void emitManualTick(String symbol, {required int deltaPaise}) {
    if (_disposed || deltaPaise == 0) return;
    _applyTick(symbol, deltaPaise);
    _batchTickNotifier.value = _batchTickNotifier.value + 1;
  }

  /// Emits one random tick batch immediately (for testing).
  void stepRandomBatch([int count = 1]) {
    if (_disposed || count <= 0) return;
    for (var i = 0; i < count; i++) {
      final symbol = _pickNextSymbol();
      final deltaPaise = _generateDeltaPaise(_notifiers[symbol]!.value);
      _applyTick(symbol, deltaPaise);
    }
    _batchTickNotifier.value = _batchTickNotifier.value + 1;
  }

  void resetPrices() {
    if (_disposed) return;
    final now = DateTime.now();
    for (final stock in StocksCatalog.all) {
      final current = _notifiers[stock.symbol]!.value;
      _notifiers[stock.symbol]!.value = StockQuote(
        symbol: stock.symbol,
        ltp: stock.startingPrice,
        previousClose: stock.startingPrice,
        lastDirection: TickDirection.neutral,
        tickSeq: current.tickSeq + 1,
        updatedAt: now,
      );
    }
    _batchTickNotifier.value = _batchTickNotifier.value + 1;
  }

  void _restartTimer() {
    _timer?.cancel();
    _timer = null;

    final currentSpeed = _speedNotifier.value;
    if (currentSpeed == FeedSpeed.paused) return;

    _timer = Timer.periodic(currentSpeed.timerInterval, (_) {
      if (_disposed) return;
      final batchCount = currentSpeed.ticksPerBatch;
      for (var i = 0; i < batchCount; i++) {
        final symbol = _pickNextSymbol();
        final quote = _notifiers[symbol]!.value;
        final deltaPaise = _generateDeltaPaise(quote);
        _applyTick(symbol, deltaPaise);
      }
      _batchTickNotifier.value = _batchTickNotifier.value + 1;
    });
  }

  String _pickNextSymbol() {
    // Round-robin blended with slight jitter ensures every stock updates reliably
    // even under normal or stress tick rates.
    if (_roundRobinIndex == 0) {
      // Occasionally jump index to avoid sterile strict-order lockstep visuals.
      _roundRobinIndex = _random.nextInt(_symbols.length);
    }
    final symbol = _symbols[_roundRobinIndex];
    _roundRobinIndex = (_roundRobinIndex + 1) % _symbols.length;
    return symbol;
  }

  int _generateDeltaPaise(StockQuote quote) {
    // Tick size in multiples of ₹0.05 (5 paise), up to ~0.35% of price.
    final maxSteps = max(2, (quote.ltp.paise * 0.0035 / 5).round());
    final steps = 1 + _random.nextInt(min(maxSteps, 18));

    // Gentle mean reversion toward previousClose to keep prices realistic.
    final driftRatio =
        (quote.ltp.paise - quote.previousClose.paise) / quote.previousClose.paise;
    final upProbability = (0.50 - driftRatio * 2.5).clamp(0.32, 0.68);
    final isUp = _random.nextDouble() < upProbability;

    final rawDelta = steps * 5 * (isUp ? 1 : -1);
    // Floor at ₹1.00 (100 paise) so prices never go zero or negative.
    if (quote.ltp.paise + rawDelta < 100) {
      return steps * 5;
    }
    return rawDelta;
  }

  void _applyTick(String symbol, int deltaPaise) {
    final notifier = _notifiers[symbol];
    if (notifier == null) return;
    final current = notifier.value;
    final nextPaise = max(100, current.ltp.paise + deltaPaise);
    final actualDelta = nextPaise - current.ltp.paise;
    final direction = actualDelta > 0
        ? TickDirection.up
        : actualDelta < 0
            ? TickDirection.down
            : current.lastDirection;

    notifier.value = current.copyWith(
      ltp: Money.fromPaise(nextPaise),
      lastDirection: direction,
      tickSeq: current.tickSeq + 1,
      updatedAt: DateTime.now(),
    );
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    for (final notifier in _notifiers.values) {
      notifier.dispose();
    }
    _batchTickNotifier.dispose();
    _speedNotifier.dispose();
  }
}
