import '../../core/money/money.dart';

enum OrderSide { buy, sell }

/// Immutable executed market order record.
class TradeOrder {
  const TradeOrder({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.executionPrice,
    required this.totalValue,
    required this.executedAt,
  });

  final String id;
  final String symbol;
  final OrderSide side;
  final int quantity;
  final Money executionPrice;
  final Money totalValue;
  final DateTime executedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'symbol': symbol,
        'side': side.name,
        'quantity': quantity,
        'executionPricePaise': executionPrice.paise,
        'totalValuePaise': totalValue.paise,
        'executedAt': executedAt.toIso8601String(),
      };

  factory TradeOrder.fromJson(Map<String, dynamic> json) {
    final sideStr = json['side'] as String? ?? 'buy';
    return TradeOrder(
      id: json['id'] as String,
      symbol: json['symbol'] as String,
      side: sideStr == OrderSide.sell.name ? OrderSide.sell : OrderSide.buy,
      quantity: (json['quantity'] as num).toInt(),
      executionPrice:
          Money.fromPaise((json['executionPricePaise'] as num).toInt()),
      totalValue: Money.fromPaise((json['totalValuePaise'] as num).toInt()),
      executedAt: DateTime.parse(json['executedAt'] as String),
    );
  }
}
