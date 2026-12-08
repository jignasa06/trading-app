import '../../core/money/money.dart';

enum TickDirection { neutral, up, down }

/// Immutable live quote snapshot for a single stock symbol.
class StockQuote {
  const StockQuote({
    required this.symbol,
    required this.ltp,
    required this.previousClose,
    required this.lastDirection,
    required this.tickSeq,
    required this.updatedAt,
  });

  final String symbol;
  final Money ltp;
  final Money previousClose;
  final TickDirection lastDirection;
  final int tickSeq;
  final DateTime updatedAt;

  Money get change => ltp - previousClose;

  double get changePercent => Money.percentOf(change, previousClose);

  StockQuote copyWith({
    Money? ltp,
    Money? previousClose,
    TickDirection? lastDirection,
    int? tickSeq,
    DateTime? updatedAt,
  }) {
    return StockQuote(
      symbol: symbol,
      ltp: ltp ?? this.ltp,
      previousClose: previousClose ?? this.previousClose,
      lastDirection: lastDirection ?? this.lastDirection,
      tickSeq: tickSeq ?? this.tickSeq,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
