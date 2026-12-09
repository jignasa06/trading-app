# 021 Trading App (Flutter)

A real-time simulated NSE equities trading application built with Flutter (stable channel). Implements multi-watchlist management, a configurable high-frequency mock market-data feed, an inline-validated Buy/Sell market order ticket, and a live-sorted portfolio Holdings view with exact integer-paise arithmetic and local persistence.

## Quick Start

No extra code generation, API keys, or backend setup required:

```bash
flutter pub get && flutter run
```

Run static analysis and the unit/widget test suite:

```bash
flutter analyze
flutter test
```

## Features

1. **Watchlists**
   - Create, rename, and delete multiple watchlists.
   - Add or remove any of the 10 NSE stocks (`RELIANCE`, `TCS`, `INFY`, `HDFCBANK`, `ICICIBANK`, `SBIN`, `ITC`, `LT`, `BHARTIARTL`, `AXISBANK`) via the stock picker sheet.
   - Drag-and-drop reordering (`ReorderableListView`) with stable `ValueKey` bindings per symbol so live price updates remain bound to the right stock.
   - Swipe/tap removal and empty states when a watchlist has no stocks or no watchlists exist.
   - Tap any row to open the Buy/Sell ticket pre-filled with that stock.
   - Persists watchlists and active selection across restarts via `SharedPreferences`.

2. **Live Prices Mimic (Market Overview)**
   - Single-source-of-truth `MarketFeed` powering Watchlist, Market Overview, Trade Ticket, and Holdings.
   - Each stock exposes an isolated `ValueNotifier<StockQuote>`; only the affected `PriceFlashCell` (`RepaintBoundary` + `AnimationController`) rebuilds and flashes green (up) or red (down) on a tick.
   - Configurable tick rate via the bolt/speed control (`Paused`, `Normal 1.5/s`, `Fast 3/s`, `Stress 6/s = 60+ ticks/sec`, `Extreme 10/s = 100 ticks/sec`), plus Reset Prices and Reset Wallet helpers.
   - Tabular figures (`FontFeature.tabularFigures`) prevent horizontal jitter under high tick rates.

3. **Buy / Sell Order Ticket**
   - Pre-fills the tapped stock and displays live LTP and projected order value (`quantity × LTP`) updating in real time.
   - Inline validation blocks empty, fractional (`1.5`), zero, or negative quantities, over-balance Buy orders, and over-held Sell orders.
   - Re-validates atomically against live LTP at submission time, updates wallet balance (`₹5,00,000.00` initial balance) and holdings weighted-average cost, records the executed order, and navigates to `OrderConfirmationScreen`.
   - Wallet balance, holdings, and order history persist across app restarts.

4. **Holdings & Orders**
   - Displays symbol, quantity, avg cost, live LTP, current value, and P&L (₹ and %) per holding.
   - Aggregate portfolio summary at the top (`Invested`, `Current Value`, `Total P&L ₹ and %`) is always equal to the exact sum of individual rows down to the paisa.
   - Sortable by `P&L` (default descending), `Value`, or `Symbol`. Re-sorts automatically when live ticks change P&L rankings without rebuilding unaffected row widgets.
   - Empty state when no holdings exist; tapping a row opens the pre-filled Buy/Sell ticket.

## Architecture & Money Handling

```text
lib/
├── core/
│   ├── constants/stocks_catalog.dart   # 10 NSE stocks + starting prices
│   ├── money/money.dart                # Exact integer-paise Money value type & en_IN formatting
│   └── theme/app_theme.dart            # Dark trading theme + tabular numerals
├── domain/models/                      # StockQuote, Watchlist, Holding, TradeOrder, FeedSpeed
├── data/
│   ├── services/market_feed.dart       # Per-symbol ValueNotifier mock feed with configurable speed
│   ├── services/storage_service.dart   # SharedPreferences JSON persistence
│   └── stores/                         # WatchlistStore & PortfolioStore (ChangeNotifier)
└── presentation/
    ├── widgets/                        # PriceFlashCell, StockIdentityTile, FeedSpeedSheet, EmptyStateView
    └── screens/                        # HomeShell, Watchlist, Market, TradeTicket, Confirmation, Holdings, Orders
```

### Exact Decimal / Money Handling
All monetary values are stored and computed as integer **paise** (`100 paise = ₹1.00`) in [`Money`](lib/core/money/money.dart) rather than IEEE-754 `double`, eliminating floating-point drift (e.g., `0.1 + 0.2 == 0.3` is exact). Weighted-average cost and partial-sell cost basis reduction use explicit half-up integer rounding (`dividedHalfUp` / `proportionalShare`), ensuring aggregate portfolio totals always equal the exact sum of individual rows.
