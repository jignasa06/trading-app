import 'package:flutter/material.dart';

import '../../../core/constants/stocks_catalog.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/market_feed.dart';
import '../../../data/stores/portfolio_store.dart';
import '../../../domain/models/feed_speed.dart';
import '../../widgets/feed_speed_sheet.dart';
import '../../widgets/price_flash_cell.dart';
import '../../widgets/stock_badge.dart';
import '../trade/trade_ticket_screen.dart';

/// Feature 2: Continuously updating Live Prices Mimic for all 10 NSE stocks.
class MarketOverviewScreen extends StatelessWidget {
  const MarketOverviewScreen({
    super.key,
    required this.marketFeed,
    required this.portfolioStore,
  });

  final MarketFeed marketFeed;
  final PortfolioStore portfolioStore;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _MarketStatusHeader(
          marketFeed: marketFeed,
          portfolioStore: portfolioStore,
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: const [
              Text(
                'SYMBOL',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                  color: AppColors.textMuted,
                ),
              ),
              Spacer(),
              Text(
                'LTP / DAY CHG',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.separated(
            itemCount: StocksCatalog.all.length,
            separatorBuilder: (_, _) => const Divider(height: 1, indent: 16),
            itemBuilder: (context, index) {
              final stock = StocksCatalog.all[index];
              return _MarketStockRow(
                key: ValueKey('market_${stock.symbol}'),
                symbol: stock.symbol,
                marketFeed: marketFeed,
                onTap: () => TradeTicketScreen.open(
                  context,
                  symbol: stock.symbol,
                  marketFeed: marketFeed,
                  portfolioStore: portfolioStore,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MarketStatusHeader extends StatelessWidget {
  const _MarketStatusHeader({
    required this.marketFeed,
    required this.portfolioStore,
  });

  final MarketFeed marketFeed;
  final PortfolioStore portfolioStore;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          ValueListenableBuilder<FeedSpeed>(
            valueListenable: marketFeed.speedListenable,
            builder: (context, speed, _) {
              final isPaused = speed == FeedSpeed.paused;
              final isStress =
                  speed == FeedSpeed.stress || speed == FeedSpeed.extreme;
              final dotColor = isPaused
                  ? AppColors.textMuted
                  : (isStress ? AppColors.warning : AppColors.positive);

              return Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        isPaused
                            ? 'Feed Paused • NSE Mock'
                            : '${speed.label} • ${speed.description}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => FeedSpeedSheet.show(
              context,
              marketFeed: marketFeed,
              portfolioStore: portfolioStore,
            ),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.speed, size: 14, color: AppColors.accent),
                  SizedBox(width: 5),
                  Text(
                    'Tick Rate',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarketStockRow extends StatelessWidget {
  const _MarketStockRow({
    super.key,
    required this.symbol,
    required this.marketFeed,
    required this.onTap,
  });

  final String symbol;
  final MarketFeed marketFeed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(child: StockIdentityTile(symbol: symbol)),
            const SizedBox(width: 12),
            PriceFlashCell(
              quoteListenable: marketFeed.quoteListenable(symbol),
            ),
          ],
        ),
      ),
    );
  }
}
