import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/database/app_database.dart';
import 'core/database/database_provider.dart';
import 'core/localization/app_language.dart';
import 'core/theme/app_theme.dart';
import 'features/customers/screens/customers_screen.dart';
import 'features/orders/screens/billing_screen.dart';
import 'features/orders/screens/order_details_screen.dart';
import 'features/products/screens/product_screen.dart';
import 'features/reports/screens/reports_screen.dart';
import 'features/settings/screens/settings_screen.dart';

// ============================================================
// DATABASE PROVIDERS
// ============================================================

final ordersHistoryProvider = FutureProvider.autoDispose<List<Order>>((
  ref,
) async {
  final database = ref.watch(appDatabaseProvider);
  return database.getAllOrders();
});

class DashboardData {
  final int todayOrders;
  final int todayChargesInPaisa;
  final int totalCustomers;
  final int pendingDeliveries;
  final int outstandingInPaisa;
  final List<Order> recentOrders;

  const DashboardData({
    required this.todayOrders,
    required this.todayChargesInPaisa,
    required this.totalCustomers,
    required this.pendingDeliveries,
    required this.outstandingInPaisa,
    required this.recentOrders,
  });
}

final dashboardOverviewProvider = FutureProvider.autoDispose<DashboardData>((
  ref,
) async {
  final database = ref.watch(appDatabaseProvider);

  final orders = await database.getAllOrders();
  final customers = await database.getAllCustomers();

  final now = DateTime.now();

  final todayOrders = orders.where((order) {
    return order.createdAt.year == now.year &&
        order.createdAt.month == now.month &&
        order.createdAt.day == now.day;
  }).toList();

  final todayCharges = todayOrders.fold<int>(
    0,
    (total, order) => total + order.totalInPaisa,
  );

  final pendingDeliveries = orders
      .where((order) => order.processingStatus != 'Delivered')
      .length;

  var outstanding = 0;

  for (final order in orders) {
    outstanding += await database.getOutstandingBalanceInPaisa(order.id);
  }

  return DashboardData(
    todayOrders: todayOrders.length,
    todayChargesInPaisa: todayCharges,
    totalCustomers: customers.length,
    pendingDeliveries: pendingDeliveries,
    outstandingInPaisa: outstanding,
    recentOrders: orders.take(5).toList(),
  );
});

// ============================================================
// APPLICATION ENTRY POINT
// ============================================================

void main() {
  runApp(const ProviderScope(child: ChakkiFlowApp()));
}

class ChakkiFlowApp extends ConsumerWidget {
  const ChakkiFlowApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final languageState = ref.watch(appLanguageProvider);
    final language = languageState.value ?? AppLanguage.english;
    final isUrdu = language == AppLanguage.urdu;

    return MaterialApp(
      title: 'ChakkiFlow',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      locale: Locale(isUrdu ? 'ur' : 'en'),
      supportedLocales: const [Locale('en'), Locale('ur')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) {
        return Directionality(
          textDirection: isUrdu ? TextDirection.rtl : TextDirection.ltr,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const MainNavigation(),
    );
  }
}

// ============================================================
// MAIN NAVIGATION
// ============================================================

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int selectedIndex = 0;

  final List<Widget> pages = const [
    DashboardScreen(),
    OrdersScreen(),
    CustomersScreen(),
    ReportsScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final isUrdu = Localizations.localeOf(context).languageCode == 'ur';

    return Scaffold(
      body: IndexedStack(index: selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            selectedIndex = index;
          });
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: isUrdu ? 'ہوم' : 'Home',
          ),
          NavigationDestination(
            icon: const Icon(Icons.receipt_long_outlined),
            selectedIcon: const Icon(Icons.receipt_long),
            label: isUrdu ? 'آرڈرز' : 'Orders',
          ),
          NavigationDestination(
            icon: const Icon(Icons.people_outline),
            selectedIcon: const Icon(Icons.people),
            label: isUrdu ? 'گاہک' : 'Customers',
          ),
          NavigationDestination(
            icon: const Icon(Icons.bar_chart_outlined),
            selectedIcon: const Icon(Icons.bar_chart),
            label: isUrdu ? 'رپورٹس' : 'Reports',
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings),
            label: isUrdu ? 'ترتیبات' : 'Settings',
          ),
        ],
      ),
    );
  }
}

// ============================================================
// HOME DASHBOARD
// ============================================================

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isUrdu = Localizations.localeOf(context).languageCode == 'ur';
    final dashboardAsync = ref.watch(dashboardOverviewProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ChakkiFlow',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            if (isUrdu) const Text('چکی فلو', style: TextStyle(fontSize: 12)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isUrdu ? 'ڈیش بورڈ تازہ کریں' : 'Refresh Dashboard',
            onPressed: () {
              ref.invalidate(dashboardOverviewProvider);
            },
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: dashboardAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 12),
                Text(
                  isUrdu
                      ? 'کاروبار کا خلاصہ لوڈ نہیں ہو سکا'
                      : 'Unable to load business overview',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () {
                    ref.invalidate(dashboardOverviewProvider);
                  },
                  icon: const Icon(Icons.refresh),
                  label: Text(isUrdu ? 'دوبارہ کوشش کریں' : 'Try Again'),
                ),
              ],
            ),
          ),
        ),
        data: (data) {
          return RefreshIndicator(
            onRefresh: () {
              return ref.refresh(dashboardOverviewProvider.future);
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isUrdu ? 'کاروبار کا خلاصہ' : 'Business Overview',
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SummaryCard(
                    title: isUrdu
                        ? 'آج کے پسائی کے چارجز'
                        : "Today's Processing Charges",
                    value: _formatMoney(
                      data.todayChargesInPaisa,
                      isUrdu: isUrdu,
                    ),
                    icon: Icons.account_balance_wallet_outlined,
                    color: AppTheme.primaryGreen,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _SmallSummaryCard(
                          title: isUrdu ? 'آج کے آرڈرز' : "Today's Orders",
                          value: data.todayOrders.toString(),
                          icon: Icons.receipt_long,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SmallSummaryCard(
                          title: isUrdu ? 'گاہک' : 'Customers',
                          value: data.totalCustomers.toString(),
                          icon: Icons.people_outline,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _SmallSummaryCard(
                          title: isUrdu
                              ? 'باقی ڈیلیوریز'
                              : 'Pending Deliveries',
                          value: data.pendingDeliveries.toString(),
                          icon: Icons.pending_actions,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SmallSummaryCard(
                          title: isUrdu ? 'باقی ادائیگی' : 'Outstanding',
                          value: _formatMoney(
                            data.outstandingInPaisa,
                            isUrdu: isUrdu,
                          ),
                          icon: Icons.money_off,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Text(
                    isUrdu ? 'فوری کام' : 'Quick Actions',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 58,
                    child: FilledButton.icon(
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const BillingScreen(),
                          ),
                        );

                        ref.invalidate(dashboardOverviewProvider);
                        ref.invalidate(ordersHistoryProvider);
                      },
                      icon: const Icon(Icons.add),
                      label: Text(
                        isUrdu ? 'نیا آرڈر' : 'New Order',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _ActionCard(
                          title: isUrdu ? 'اشیاء' : 'Products',
                          icon: Icons.grain,
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const ProductScreen(),
                              ),
                            );
                            ref.invalidate(dashboardOverviewProvider);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _ActionCard(
                          title: isUrdu ? 'آرڈرز دیکھیں' : 'View Orders',
                          icon: Icons.history,
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const OrdersScreen(),
                              ),
                            );
                            ref.invalidate(dashboardOverviewProvider);
                            ref.invalidate(ordersHistoryProvider);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Text(
                    isUrdu ? 'حالیہ آرڈرز' : 'Recent Orders',
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (data.recentOrders.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Center(
                          child: Column(
                            children: [
                              const Icon(
                                Icons.inbox_outlined,
                                size: 38,
                                color: Colors.grey,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                isUrdu
                                    ? 'ابھی کوئی آرڈر موجود نہیں'
                                    : 'No orders yet',
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    ...data.recentOrders.map(
                      (order) => _OrderHistoryCard(order: order),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ============================================================
// LARGE SUMMARY CARD
// ============================================================

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 5),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// SMALL SUMMARY CARD
// ============================================================

class _SmallSummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const _SmallSummaryCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppTheme.primaryGreen),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 5),
            Text(
              value,
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// QUICK ACTION CARD
// ============================================================

class _ActionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const _ActionCard({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(icon, size: 28, color: AppTheme.primaryGreen),
              const SizedBox(height: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// ORDERS HISTORY SCREEN
// ============================================================

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isUrdu = Localizations.localeOf(context).languageCode == 'ur';
    final ordersAsync = ref.watch(ordersHistoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isUrdu ? 'آرڈرز کی تفصیلات' : 'Order History',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: isUrdu ? 'تازہ کریں' : 'Refresh',
            onPressed: () => ref.invalidate(ordersHistoryProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ordersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 12),
                Text(
                  isUrdu ? 'آرڈرز لوڈ نہیں ہو سکے' : 'Unable to load orders',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(ordersHistoryProvider),
                  icon: const Icon(Icons.refresh),
                  label: Text(isUrdu ? 'دوبارہ کوشش کریں' : 'Try Again'),
                ),
              ],
            ),
          ),
        ),
        data: (orders) {
          if (orders.isEmpty) {
            return RefreshIndicator(
              onRefresh: () {
                return ref.refresh(ordersHistoryProvider.future);
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 150),
                  const Icon(
                    Icons.receipt_long_outlined,
                    size: 64,
                    color: Colors.grey,
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      isUrdu ? 'ابھی کوئی آرڈر موجود نہیں' : 'No orders yet',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      isUrdu
                          ? 'نئے آرڈرز یہاں دکھائی دیں گے۔'
                          : 'New grain intakes will appear here.',
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () {
              return ref.refresh(ordersHistoryProvider.future);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  isUrdu
                      ? 'کل آرڈرز: ${orders.length}'
                      : '${orders.length} order(s)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 12),
                ...orders.map((order) => _OrderHistoryCard(order: order)),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ============================================================
// ORDER HISTORY CARD
// ============================================================

class _OrderHistoryCard extends ConsumerWidget {
  final Order order;

  const _OrderHistoryCard({required this.order});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isUrdu = Localizations.localeOf(context).languageCode == 'ur';
    final status = order.processingStatus;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (context) => OrderDetailsScreen(orderId: order.id),
            ),
          );

          ref.invalidate(ordersHistoryProvider);
          ref.invalidate(dashboardOverviewProvider);
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.receipt_long, color: AppTheme.primaryGreen),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      order.invoiceNumber,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  _OrderStatusChip(status: status),
                ],
              ),
              const Divider(height: 24),
              _OrderInfoRow(
                icon: Icons.person_outline,
                label: isUrdu ? 'گاہک' : 'Customer',
                value:
                    order.customerName ??
                    (isUrdu ? 'عام گاہک' : 'Walk-in Customer'),
              ),
              const SizedBox(height: 10),
              _OrderInfoRow(
                icon: Icons.calendar_today_outlined,
                label: isUrdu ? 'تاریخ' : 'Date',
                value: _formatDate(order.createdAt, isUrdu: isUrdu),
              ),
              const SizedBox(height: 10),
              _OrderInfoRow(
                icon: Icons.account_balance_wallet_outlined,
                label: isUrdu ? 'کل چارجز' : 'Total Charges',
                value: _formatMoney(order.totalInPaisa, isUrdu: isUrdu),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isUrdu ? 'تفصیلات دیکھیں' : 'View Details',
                      style: const TextStyle(
                        color: AppTheme.primaryGreen,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.arrow_forward_ios,
                      size: 12,
                      color: AppTheme.primaryGreen,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// ORDER STATUS CHIP
// ============================================================

class _OrderStatusChip extends StatelessWidget {
  final String status;

  const _OrderStatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final isUrdu = Localizations.localeOf(context).languageCode == 'ur';

    final label = switch (status) {
      'Received' => isUrdu ? 'موصول' : 'Received',
      'Processing' => isUrdu ? 'پسائی جاری' : 'Processing',
      'Ready' => isUrdu ? 'تیار' : 'Ready',
      'Delivered' => isUrdu ? 'حوالے کر دیا' : 'Delivered',
      _ => status,
    };

    return Chip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
    );
  }
}

// ============================================================
// ORDER INFORMATION ROW
// ============================================================

class _OrderInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _OrderInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// FORMATTING HELPERS
// ============================================================

String _formatMoney(int paisa, {required bool isUrdu}) {
  final amount = (paisa / 100).toStringAsFixed(2);
  return isUrdu ? 'روپے $amount' : 'Rs. $amount';
}

String _formatDate(DateTime date, {required bool isUrdu}) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final year = date.year.toString();

  return isUrdu ? '$year/$month/$day' : '$day/$month/$year';
}
