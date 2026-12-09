import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/stores/portfolio_store.dart';
import '../../../domain/models/order.dart';
import '../../widgets/empty_state_view.dart';

/// Displays persisted executed order history and wallet summary.
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({
    super.key,
    required this.portfolioStore,
    required this.onBrowseMarket,
  });

  final PortfolioStore portfolioStore;
  final VoidCallback onBrowseMarket;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: portfolioStore,
      builder: (context, _) {
        final orders = portfolioStore.orders;
        if (orders.isEmpty) {
          return EmptyStateView(
            icon: Icons.receipt_long_outlined,
            title: 'No Executed Orders',
            subtitle:
                'Your simulated Buy and Sell market orders will appear here and persist across restarts.',
            actionLabel: 'Browse Market',
            onAction: onBrowseMarket,
          );
        }

        final timeFmt = DateFormat('dd MMM, hh:mm:ss a');

        return Column(
          children: [
            Container(
              color: AppColors.surface,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'ORDER HISTORY (${orders.length})',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: AppColors.textMuted,
                    ),
                  ),
                  Text(
                    'Wallet: ${portfolioStore.walletBalance.format()}',
                    style: AppTheme.tabularNumber.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                itemCount: orders.length,
                separatorBuilder: (_, _) => const Divider(height: 1, indent: 16),
                itemBuilder: (context, index) {
                  final order = orders[index];
                  final isBuy = order.side == OrderSide.buy;
                  final sideColor =
                      isBuy ? AppColors.positive : AppColors.negative;

                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: sideColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isBuy ? 'BUY' : 'SELL',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: sideColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${order.symbol} • ${order.quantity} qty',
                                style: AppTheme.tabularNumber.copyWith(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                timeFmt.format(order.executedAt),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              order.totalValue.format(),
                              style: AppTheme.tabularNumber.copyWith(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '@ ${order.executionPrice.format()}',
                              style: AppTheme.tabularNumber.copyWith(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
