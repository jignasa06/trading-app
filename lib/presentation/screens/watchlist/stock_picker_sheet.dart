import 'package:flutter/material.dart';

import '../../../core/constants/stocks_catalog.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/services/market_feed.dart';
import '../../../data/stores/watchlist_store.dart';
import '../../widgets/price_flash_cell.dart';
import '../../widgets/stock_badge.dart';

/// Modal picker displaying all 10 available stocks to add/remove from a watchlist.
class StockPickerSheet extends StatelessWidget {
  const StockPickerSheet({
    super.key,
    required this.watchlistId,
    required this.watchlistStore,
    required this.marketFeed,
  });

  final String watchlistId;
  final WatchlistStore watchlistStore;
  final MarketFeed marketFeed;

  static Future<void> show(
    BuildContext context, {
    required String watchlistId,
    required WatchlistStore watchlistStore,
    required MarketFeed marketFeed,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.92,
        expand: false,
        builder: (context, scrollController) => _StockPickerBody(
          watchlistId: watchlistId,
          watchlistStore: watchlistStore,
          marketFeed: marketFeed,
          scrollController: scrollController,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _StockPickerBody extends StatelessWidget {
  const _StockPickerBody({
    required this.watchlistId,
    required this.watchlistStore,
    required this.marketFeed,
    required this.scrollController,
  });

  final String watchlistId;
  final WatchlistStore watchlistStore;
  final MarketFeed marketFeed;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: watchlistStore,
      builder: (context, _) {
        final watchlist = watchlistStore.watchlists
            .where((w) => w.id == watchlistId)
            .firstOrNull;
        final currentSymbols = watchlist?.symbols.toSet() ?? <String>{};

        return Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add Stocks to ${watchlist?.name ?? 'Watchlist'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${currentSymbols.length} of ${StocksCatalog.all.length} stocks selected',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                controller: scrollController,
                itemCount: StocksCatalog.all.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, indent: 16),
                itemBuilder: (context, index) {
                  final stock = StocksCatalog.all[index];
                  final isSelected = currentSymbols.contains(stock.symbol);

                  return InkWell(
                    onTap: () => watchlistStore.toggleStock(
                      watchlistId,
                      stock.symbol,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      child: Row(
                        children: [
                          Icon(
                            isSelected
                                ? Icons.check_circle
                                : Icons.add_circle_outline,
                            color: isSelected
                                ? AppColors.positive
                                : AppColors.textSecondary,
                            size: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: StockIdentityTile(symbol: stock.symbol),
                          ),
                          const SizedBox(width: 8),
                          PriceFlashCell(
                            quoteListenable:
                                marketFeed.quoteListenable(stock.symbol),
                          ),
                        ],
                      ),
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
