import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zero21_trading/app.dart';
import 'package:zero21_trading/core/constants/stocks_catalog.dart';
import 'package:zero21_trading/core/money/money.dart';
import 'package:zero21_trading/data/services/market_feed.dart';
import 'package:zero21_trading/data/services/storage_service.dart';
import 'package:zero21_trading/data/stores/portfolio_store.dart';
import 'package:zero21_trading/data/stores/watchlist_store.dart';
import 'package:zero21_trading/domain/models/feed_speed.dart';
import 'package:zero21_trading/domain/models/order.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'Feature 4: holding lifecycle, row fields, sort pills (P&L/Value/Symbol), '
      'aggregate parity, tap-to-trade, and sell-to-zero removal',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    var storage = await StorageService.create();
    final feed = MarketFeed(initialSpeed: FeedSpeed.paused, autoStart: false);
    addTearDown(feed.dispose);
    final watchlistStore = WatchlistStore(storage);
    final portfolioStore = PortfolioStore(storage, feed);

    await tester.pumpWidget(
      Zero21TradingApp(
        marketFeed: feed,
        watchlistStore: watchlistStore,
        portfolioStore: portfolioStore,
      ),
    );

    // Empty state initially.
    await tester.tap(find.text('Holdings'));
    await tester.pumpAndSettle();
    expect(find.text('No Holdings Yet'), findsOneWidget);

    // Buy 2 ITC @ ₹478.90 and 1 SBIN @ ₹832.65.
    await portfolioStore.placeOrder(
      symbol: 'ITC',
      side: OrderSide.buy,
      rawQuantity: '2',
    );
    await portfolioStore.placeOrder(
      symbol: 'SBIN',
      side: OrderSide.buy,
      rawQuantity: '1',
    );
    await tester.pumpAndSettle();

    // Verify row fields: symbol, qty, avg cost, LTP, current value, P&L (₹ and %).
    expect(find.text('ITC'), findsOneWidget);
    expect(find.text('2 qty'), findsOneWidget);
    expect(find.textContaining('Avg ₹478.90'), findsOneWidget);
    expect(find.text('SBIN'), findsOneWidget);
    expect(find.text('1 qty'), findsOneWidget);
    expect(find.textContaining('Avg ₹832.65'), findsOneWidget);

    // Move ITC +₹10.00 (+₹20.00 total) and SBIN -₹10.00 (-₹10.00 total).
    feed.emitManualTick('ITC', deltaPaise: 1000);
    feed.emitManualTick('SBIN', deltaPaise: -1000);
    await tester.pump();

    // Verify individual P&L and exact aggregate summary.
    expect(find.textContaining('+₹20.00'), findsOneWidget);
    expect(find.textContaining('-₹10.00'), findsOneWidget);
    // Aggregate: Invested = 957.80 + 832.65 = 1,790.45; Current = 977.80 + 822.65 = 1,800.45; P&L = +10.00
    expect(find.text('₹1,790.45'), findsOneWidget);
    expect(find.text('₹1,800.45'), findsOneWidget);
    expect(find.text('+₹10.00'), findsOneWidget);

    // Default sort is P&L descending -> ITC (+20) above SBIN (-10).
    expect(
      tester.getTopLeft(find.text('ITC')).dy,
      lessThan(tester.getTopLeft(find.text('SBIN')).dy),
    );

    // Sort by Symbol (ascending) -> ITC above SBIN, toggle descending -> SBIN above ITC.
    await tester.tap(find.text('Symbol'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('ITC')).dy,
      lessThan(tester.getTopLeft(find.text('SBIN')).dy),
    );
    await tester.tap(find.text('Symbol'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('SBIN')).dy,
      lessThan(tester.getTopLeft(find.text('ITC')).dy),
    );

    // Sort by Value (descending) -> ITC (₹977.80) above SBIN (₹822.65).
    await tester.tap(find.text('Value'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('ITC')).dy,
      lessThan(tester.getTopLeft(find.text('SBIN')).dy),
    );

    // Switch back to P&L descending, then surge SBIN +₹50 -> SBIN crosses from loss to gain (+₹40 > +₹20) and moves to top.
    await tester.tap(find.text('P&L'));
    await tester.pumpAndSettle();
    feed.emitManualTick('SBIN', deltaPaise: 5000);
    await tester.pump();
    expect(
      tester.getTopLeft(find.text('SBIN')).dy,
      lessThan(tester.getTopLeft(find.text('ITC')).dy),
    );

    // Verify aggregate equals exact sum of rows after surge.
    final summary = portfolioStore.computeSummary();
    var rowSumPnl = Money.zero;
    for (final h in portfolioStore.holdings) {
      rowSumPnl += h.pnlAt(feed.quote(h.symbol).ltp);
    }
    expect(summary.totalPnl, equals(rowSumPnl));

    // Persistence check across simulated restart.
    storage = await StorageService.create();
    final restored = PortfolioStore(storage, feed);
    expect(restored.holdings.length, 2);
    expect(restored.heldQuantity('ITC'), 2);
    expect(restored.heldQuantity('SBIN'), 1);

    // Tapping a holding row opens pre-filled Buy/Sell ticket.
    await tester.tap(find.text('SBIN'));
    await tester.pumpAndSettle();
    expect(find.text('Order Ticket'), findsOneWidget);
    expect(find.text('SBIN'), findsOneWidget);

    // Sell SBIN to zero -> SBIN is removed from Holdings.
    await tester.tap(find.text('SELL'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('trade_submit_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('SBIN'), findsNothing);
    expect(find.text('HOLDINGS (1)'), findsOneWidget);
  });

  testWidgets(
      'Feature 4: all 10 stocks held stay smooth while scrolling under stress ticks',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
    final feed = MarketFeed(initialSpeed: FeedSpeed.paused, autoStart: false);
    final watchlistStore = WatchlistStore(storage);
    final portfolioStore = PortfolioStore(storage, feed);

    // Buy 1 share of all 10 stocks.
    for (final stock in StocksCatalog.all) {
      final result = await portfolioStore.placeOrder(
        symbol: stock.symbol,
        side: OrderSide.buy,
        rawQuantity: '1',
      );
      expect(result.success, isTrue);
    }

    await tester.pumpWidget(
      Zero21TradingApp(
        marketFeed: feed,
        watchlistStore: watchlistStore,
        portfolioStore: portfolioStore,
      ),
    );

    await tester.tap(find.text('Holdings'));
    await tester.pumpAndSettle();
    expect(find.text('HOLDINGS (10)'), findsOneWidget);

    // Enable 60+ ticks/sec stress mode and scroll smoothly through all 10 holdings.
    feed.setSpeed(FeedSpeed.stress);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }

    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }

    // Aggregate parity holds even under stress ticks.
    final summary = portfolioStore.computeSummary();
    var sumInvested = Money.zero;
    var sumCurrent = Money.zero;
    for (final h in portfolioStore.holdings) {
      sumInvested += h.invested;
      sumCurrent += h.currentValueAt(feed.quote(h.symbol).ltp);
    }
    expect(summary.totalInvested, equals(sumInvested));
    expect(summary.totalCurrentValue, equals(sumCurrent));
    expect(summary.totalPnl, equals(sumCurrent - sumInvested));

    feed.setSpeed(FeedSpeed.paused);
    await tester.pump();
    feed.dispose();
  });
}
