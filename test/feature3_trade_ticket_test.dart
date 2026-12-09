import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zero21_trading/app.dart';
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
      'Feature 3: validation blocks empty/zero/negative/fractional, over-balance buy, and oversell',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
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

    // Open ticket from Watchlist row (TCS @ ₹4,120.75).
    await tester.tap(find.text('TCS'));
    await tester.pumpAndSettle();
    expect(find.text('Order Ticket'), findsOneWidget);
    expect(find.text('TCS'), findsOneWidget);

    final qtyField = find.byKey(const Key('trade_qty_field'));
    final submitBtn = find.byKey(const Key('trade_submit_button'));

    // Empty quantity
    await tester.enterText(qtyField, '');
    await tester.pump();
    expect(find.text('Enter a quantity to continue.'), findsOneWidget);
    await tester.tap(submitBtn);
    await tester.pump();
    expect(find.text('Order Ticket'), findsOneWidget);

    // Zero quantity
    await tester.enterText(qtyField, '0');
    await tester.pump();
    expect(find.text('Quantity must be greater than 0.'), findsOneWidget);
    await tester.tap(submitBtn);
    await tester.pump();
    expect(find.text('Order Ticket'), findsOneWidget);

    // Negative quantity
    await tester.enterText(qtyField, '-3');
    await tester.pump();
    expect(find.text('Quantity must be greater than 0.'), findsOneWidget);

    // Fractional quantity
    await tester.enterText(qtyField, '2.5');
    await tester.pump();
    expect(
      find.text('Fractional shares are not allowed. Enter a whole number.'),
      findsOneWidget,
    );

    // Over-balance Buy (200 * ₹4,120.75 = ₹8,24,150 > ₹5,00,000)
    await tester.enterText(qtyField, '200');
    await tester.pump();
    expect(find.textContaining('Insufficient balance'), findsOneWidget);
    await tester.tap(submitBtn);
    await tester.pump();
    expect(find.text('Order Ticket'), findsOneWidget);
    expect(portfolioStore.orders, isEmpty);

    // Switch to SELL when holding 0 shares
    await tester.tap(find.text('SELL'));
    await tester.pump();
    await tester.enterText(qtyField, '1');
    await tester.pump();
    expect(
      find.text('You do not hold any TCS shares to sell.'),
      findsOneWidget,
    );
    await tester.tap(submitBtn);
    await tester.pump();
    expect(find.text('Order Ticket'), findsOneWidget);
  });

  testWidgets(
      'Feature 3: real-time LTP/order value updates, exact decimal buy/avg cost, '
      'open from Holdings, oversell block, sell execution & restart persistence',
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

    // Open ticket for INFY (starting ₹1,865.20).
    await tester.tap(find.text('INFY'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('trade_qty_field')), '2');
    await tester.pump();
    expect(find.text('₹3,730.40'), findsOneWidget);

    // LTP ticks while ticket is open (+₹0.15 -> ₹1,865.35; 2 * 1865.35 = ₹3,730.70).
    feed.emitManualTick('INFY', deltaPaise: 15);
    await tester.pump();
    expect(find.text('₹1,865.35'), findsWidgets);
    expect(find.text('₹3,730.70'), findsOneWidget);

    // Submit Buy 2 @ ₹1,865.35.
    await tester.tap(find.byKey(const Key('trade_submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('BUY ORDER EXECUTED'), findsOneWidget);
    expect(find.text('₹3,730.70'), findsOneWidget);
    expect(
      portfolioStore.walletBalance,
      equals(PortfolioStore.defaultInitialBalance - const Money(373070)),
    );

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Tick INFY by +₹0.30 -> ₹1,865.65, open from Holdings row (pre-filled INFY).
    feed.emitManualTick('INFY', deltaPaise: 30);
    await tester.tap(find.text('Holdings'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('INFY'));
    await tester.pumpAndSettle();
    expect(find.text('Order Ticket'), findsOneWidget);
    expect(find.text('INFY'), findsOneWidget);
    expect(find.text('Held: 2 shares'), findsOneWidget);

    // Buy 1 more @ ₹1,865.65 -> total invested = 3730.70 + 1865.65 = 5596.35; avg = 1865.45.
    await tester.tap(find.byKey(const Key('trade_submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('3 shares @ ₹1,865.45 avg'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Open ticket again from Holdings, try selling 4 (held 3) -> blocked.
    await tester.tap(find.text('INFY'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SELL'));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('trade_qty_field')), '4');
    await tester.pump();
    expect(
      find.text('Insufficient holdings: you hold 3 shares.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('trade_submit_button')));
    await tester.pump();
    expect(find.text('Order Ticket'), findsOneWidget);

    // Sell 1 share @ ₹1,865.65 -> succeeds, 2 shares remain.
    await tester.enterText(find.byKey(const Key('trade_qty_field')), '1');
    await tester.pump();
    await tester.tap(find.byKey(const Key('trade_submit_button')));
    await tester.pumpAndSettle();
    expect(find.text('SELL ORDER EXECUTED'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Check Orders tab shows all 3 orders.
    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    expect(find.text('ORDER HISTORY (3)'), findsOneWidget);

    // Simulate cold restart -> wallet, holdings, and order history restored.
    storage = await StorageService.create();
    final restoredPortfolio = PortfolioStore(storage, feed);
    expect(restoredPortfolio.walletBalance, equals(portfolioStore.walletBalance));
    expect(restoredPortfolio.heldQuantity('INFY'), 2);
    expect(restoredPortfolio.orders.length, 3);
    expect(restoredPortfolio.orders.first.side, OrderSide.sell);
  });
}
