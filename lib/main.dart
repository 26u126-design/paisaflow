import 'package:flutter/material.dart';

import 'core/models.dart';
import 'core/store.dart';
import 'core/upi_parser.dart';
import 'services/android_bridge.dart';
import 'ui/screens/analytics_screen.dart';
import 'ui/screens/home_screen.dart';
import 'ui/screens/review_screen.dart';
import 'ui/screens/settings_screen.dart';
import 'ui/theme.dart';
import 'ui/widgets/calculator_sheet.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(PaisaFlowApp(store: ExpenseStore(useDatabase: true)));
}

class PaisaFlowApp extends StatefulWidget {
  final ExpenseStore store;

  const PaisaFlowApp({super.key, required this.store});

  @override
  State<PaisaFlowApp> createState() => _PaisaFlowAppState();
}

class _PaisaFlowAppState extends State<PaisaFlowApp>
    with WidgetsBindingObserver {
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncNativeQueue();
    }
  }

  Future<void> _bootstrap() async {
    await widget.store.init();
    await _syncNativeQueue();
    final action = await AndroidBridge.consumeLaunchAction();
    if (action == 'open_cash_entry' && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        CalculatorSheet.show(
          context,
          store: widget.store,
          direction: TxnDirection.debit,
          accountId: 'cash',
        );
      });
    }
  }

  Future<void> _syncNativeQueue() async {
    final queued = await AndroidBridge.drainPendingNotifications();
    for (final item in queued) {
      final parsed = UpiNotificationParser.parse(
        title: (item['title'] as String?) ?? '',
        body: (item['body'] as String?) ?? '',
        packageName: (item['packageName'] as String?) ?? '',
        timestamp: item['timestampMs'] is int
            ? DateTime.fromMillisecondsSinceEpoch(item['timestampMs'] as int)
            : null,
      );
      if (parsed != null) {
        await widget.store.ingestParsedNotification(parsed);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PaisaFlow',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) {
          if (!widget.store.initialized) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          final pendingCount = widget.store.pendingReviews.length;

          return Scaffold(
            appBar: AppBar(
              title: const Text(
                'PaisaFlow',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              actions: [
                IconButton(
                  tooltip: 'Sync GPay/UPI queue',
                  onPressed: _syncNativeQueue,
                  icon: const Icon(Icons.sync_rounded),
                ),
              ],
            ),
            body: IndexedStack(
              index: _tabIndex,
              children: [
                HomeScreen(
                  store: widget.store,
                  onOpenReview: () => setState(() => _tabIndex = 2),
                ),
                AnalyticsScreen(store: widget.store),
                ReviewScreen(store: widget.store),
                SettingsScreen(store: widget.store),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tabIndex,
              onDestinationSelected: (i) => setState(() => _tabIndex = i),
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.pie_chart_outline_rounded),
                  selectedIcon: Icon(Icons.pie_chart_rounded),
                  label: 'Home',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.bar_chart_outlined),
                  selectedIcon: Icon(Icons.bar_chart_rounded),
                  label: 'Insights',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: pendingCount > 0,
                    label: Text('$pendingCount'),
                    child: const Icon(Icons.inbox_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: pendingCount > 0,
                    label: Text('$pendingCount'),
                    child: const Icon(Icons.inbox_rounded),
                  ),
                  label: 'Review',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings_rounded),
                  label: 'Settings',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
