# Квартплата — Flutter Cashew migration (experimental)
Independent native implementation in this directory; existing web branch remains intact.

## Upstream attribution
Cashew, James Kokoska and contributors: https://github.com/jameskokoska/Cashew/tree/9cfbe50c16d95429891d44faf5f2c77a3abdb93b
GPL-3.0 license in LICENSE. Extracted original widgets (Button, Tappable/FadedButton, TextFont, CountNumber/CountUp, AnimatedExpanded, OpenContainerNavigation) keep upstream implementation and class names. Adapter replaces global financial state, font and wallet dependencies. UI compositions in ui.dart derive from TransactionsAmountBox, CategoryEntry, CategoryIcon, MonthSelector, SettingsContainer, BottomNavBar, PopupFramework and colors.dart; these are adaptations, not byte-identical copies. Bottom sheets use Cashew's vendored modified sliding_sheet with original openBottomSheet and PopupFramework. PageFrameworkSliverAppBar, its sizing and color helpers, FadeIndexedStack, and openPopup were extracted from the same revision. CashewPage is a utility-specific wrapper (not the entire original PageFramework); wide layout uses a NavigationRail rather than the original sidebar. Charts remain preliminary. Avenir not copied; Roboto is temporary until licensed font selection.

## Review slice
Three tabs, upper menu, previous-month default, customizable day, period snapshots, meter/quantity/fixed/manual billing, adjustments, local JSON and share report. Template catalog is preliminary: linked and multi-tariff calculations, meter replacement, reorder, detailed analytics, notifications and PNG export not implemented yet. Archive is effective next period. Legacy v1/v2 migration assumes day 5 and rejects conflicting saved/edit drafts; existing backups are not overwritten. Production-grade atomic persistence and continuity checks are still required. No payment tracking, banking or server.

## Build
Flutter 3.32.8; run flutter pub get, flutter test. CI generates Android scaffold separately and builds debug APK. Do not treat this as a stable APK until CI and device tests pass.

Next UI layer: TextInput, SaveBottomButton, AddGradientOnTop, CalculatorButton and AnimatedScaleOpacity extracted from Cashew. CategoryIcon and MonthSelector retain its visual hierarchy and animation values but use utility data and Material Symbols; the month list is a lazy finite list rather than the original database-driven infinite scroll. AdjustmentEditor is a utility-specific full-page form with a numeric keypad composed from CalculatorButton (not the full original financial SelectAmount evaluator). ChargeRow follows CategoryEntry layout. TransactionEntry, complete native MonthSelector PageView synchronization and full service editor migration remain pending.
