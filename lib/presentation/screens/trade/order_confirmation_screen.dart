import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/stocks_catalog.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/models/order.dart';
import '../../../domain/models/holding.dart';
import '../../../core/money/money.dart';

/// Confirmation receipt displayed after a simulated market order executes.
class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({
    super.key,
    required this.order,
    required this.updatedBalance,
    required this.updatedHolding,
  });

  final TradeOrder order;
  final Money updatedBalance;
  final Holding? updatedHolding;

  @override
  Widget build(BuildContext context) {
    final isBuy = order.side == OrderSide.buy;
    final accentColor = isBuy ? AppColors.positive : AppColors.negative;
    final stock = StocksCatalog.find(order.symbol);
    final formattedTime =
        DateFormat('dd MMM yyyy, hh:mm:ss a').format(order.executedAt);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Order Confirmation'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const SizedBox(height: 8),
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(color: accentColor, width: 1.5),
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        color: accentColor,
                        size: 38,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '${isBuy ? 'BUY' : 'SELL'} ORDER EXECUTED',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: accentColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${order.quantity} ${order.symbol}',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (stock != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        stock.companyName,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _ReceiptRow(
                              label: 'Execution Price (LTP)',
                              value: order.executionPrice.format(),
                              isTabular: true,
                            ),
                            const Divider(height: 20),
                            _ReceiptRow(
                              label: 'Quantity',
                              value: '${order.quantity} shares',
                              isTabular: true,
                            ),
                            const Divider(height: 20),
                            _ReceiptRow(
                              label: 'Total Order Value',
                              value: order.totalValue.format(),
                              isBold: true,
                              isTabular: true,
                            ),
                            const Divider(height: 20),
                            _ReceiptRow(
                              label: 'Updated Wallet Balance',
                              value: updatedBalance.format(),
                              isTabular: true,
                            ),
                            const Divider(height: 20),
                            _ReceiptRow(
                              label: 'Position After Trade',
                              value: updatedHolding == null
                                  ? '0 shares (Closed)'
                                  : '${updatedHolding!.quantity} shares @ ${updatedHolding!.avgCost.format()} avg',
                              isTabular: true,
                            ),
                            const Divider(height: 20),
                            _ReceiptRow(
                              label: 'Order ID',
                              value: order.id,
                            ),
                            const Divider(height: 20),
                            _ReceiptRow(
                              label: 'Executed At',
                              value: formattedTime,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'Done',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.isTabular = false,
  });

  final String label;
  final String value;
  final bool isBold;
  final bool isTabular;

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      fontSize: isBold ? 15 : 13.5,
      fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
      color: AppColors.textPrimary,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: isTabular
                ? AppTheme.tabularNumber.merge(baseStyle)
                : baseStyle,
          ),
        ),
      ],
    );
  }
}
