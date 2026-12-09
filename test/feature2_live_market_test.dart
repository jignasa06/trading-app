import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zero21_trading/app.dart';
import 'package:zero21_trading/core/constants/stocks_catalog.dart';
import 'package:zero21_trading/core/theme/app_theme.dart';
import 'package:zero21_trading/data/services/market_feed.dart';
import 'package:zero21_trading/data/services/storage_service.dart';
import 'package:zero21_trading/data/stores/portfolio_store.dart';
import 'package:zero21_trading/data/stores/watchlist_store.dart';
import 'package:zero21_trading/domain/models/feed_speed.dart';
import 'package:zero21_trading/presentation/widgets/price_flash_cell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Only affected PriceFlashCell rebuilds when one stock ticks',
      (tester) async {
    final feed = MarketFeed(initialSpeed: FeedSpeed.paused, autoStart: false);
    addTearDown(feed.dispose);

    var relianceBuilds = 0;
    var tcsBuilds = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Column(
            children: [
              ValueListenableBuilder(
                valueListenable: feed.quoteListenable('RELIANCE'),
                builder: (_, _, _) {
                  relianceBuilds++;
                  return PriceFlashCell(
                    quoteListenable: feed.quoteListenable('RELIANCE'),
                  );
                },
              ),
              ValueListenableBuilder(
                valueListenable: feed.quoteListenable('TCS'),
                builder: (_, _, _) {
                  tcsBuilds++;
                  return PriceFlashCell(
                    quoteListenable: feed.quoteListenable('TCS'),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );

    expect(relianceBuilds, 1);
    expect(tcsBuilds, 1);

    // Tick RELIANCE 5 times; only RELIANCE rebuilds, TCS stays at 1 build.
    for (var i = 0; i < 5; i++) {
      feed.emitManualTick('RELIANCE', deltaPaise: 50);
      await tester.pump();
    }

    expect(relianceBuilds, 6);
    expect(tcsBuilds, 1);
  });

  testWidgets('Up tick vs down tick shows distinct flash color and direction',
      (tester) async {
    final feed = MarketFeed(initialSpeed: FeedSpeed.paused, autoStart: false);
    addTearDown(feed.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: PriceFlashCell(
            quoteListenable: feed.quoteListenable('INFY'),
          ),
        ),
      ),
    );

    // Initially neutral: no direction arrow icon.
    expect(find.byIcon(Icons.arrow_drop_up_rounded), findsNothing);
    expect(find.byIcon(Icons.arrow_drop_down_rounded), findsNothing);

    // Tick UP -> green arrow.
    feed.emitManualTick('INFY', deltaPaise: 100);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final upIcon = tester.widget<Icon>(find.byIcon(Icons.arrow_drop_up_rounded));
    expect(upIcon.color, equals(AppColors.positive));
    expect(find.byIcon(Icons.arrow_drop_down_rounded), findsNothing);

    // Let flash settle, then tick DOWN -> red arrow.
    await tester.pump(const Duration(milliseconds: 300));
    feed.emitManualTick('INFY', deltaPaise: -200);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final downIcon =
        tester.widget<Icon>(find.byIcon(Icons.arrow_drop_down_rounded));
    expect(downIcon.color, equals(AppColors.negative));
    expect(find.byIcon(Icons.arrow_drop_up_rounded), findsNothing);
  });

  testWidgets(
      'Navigating away and returning shows current live prices & configurable tick rate works',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
    final feed = MarketFeed(initialSpeed: FeedSpeed.paused, autoStart: false);
    final watchlistStore = WatchlistStore(storage);
    final portfolioStore = PortfolioStore(storage, feed);

    await tester.pumpWidget(
      Zero21TradingApp(
        marketFeed: feed,
        watchlistStore: watchlistStore,
        portfolioStore: portfolioStore,
      ),
    );

    // Go to Market tab.
    await tester.tap(find.text('Market'));
    await tester.pumpAndSettle();
    expect(find.text('₹1,285.50'), findsOneWidget);

    // Change tick rate via UI sheet to Stress (60+ ticks/sec).
    await tester.tap(find.text('Tick Rate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stress (6/s)'));
    await tester.pump();
    expect(feed.speed, equals(FeedSpeed.stress));

    // Close sheet and scroll Market list while stress ticks are actively arriving.
    Navigator.of(tester.element(find.text('Stress (6/s)'))).pop();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.drag(find.byType(ListView).last, const Offset(0, -150));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }

    // Pause before deterministic navigation check.
    feed.setSpeed(FeedSpeed.paused);
    await tester.pumpAndSettle();

    // Navigate away to Orders tab.
    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();

    // While away, RELIANCE ticks by +₹25.00.
    final beforePrice = feed.quote('RELIANCE').ltp;
    feed.emitManualTick('RELIANCE', deltaPaise: 2500);
    final expectedPrice = feed.quote('RELIANCE').ltp;
    expect(expectedPrice.paise, equals(beforePrice.paise + 2500));

    // Navigate back to Market -> must immediately show updated live price.
    await tester.tap(find.text('Market'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('RELIANCE'),
      -150,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text(expectedPrice.format()), findsOneWidget);
    expect(StocksCatalog.all.length, 10);

    feed.dispose();
  });
}
