import 'package:flutter/material.dart';

import '../../core/constants/stocks_catalog.dart';
import '../../core/theme/app_theme.dart';

/// Displays stock symbol, full company name, and sector tag cleanly.
class StockIdentityTile extends StatelessWidget {
  const StockIdentityTile({
    super.key,
    required this.symbol,
    this.trailingSubtext,
  });

  final String symbol;
  final String? trailingSubtext;

  @override
  Widget build(BuildContext context) {
    final stock = StocksCatalog.find(symbol);
    final company = stock?.companyName ?? symbol;
    final sector = stock?.sector ?? 'NSE';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                symbol,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: AppColors.border, width: 0.8),
              ),
              child: Text(
                sector,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          trailingSubtext ?? company,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
