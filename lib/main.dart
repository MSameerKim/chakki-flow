import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/database/app_database.dart';
import 'core/database/database_provider.dart';
import 'core/theme/app_theme.dart';
import 'features/products/screens/product_screen.dart';
import 'features/customers/screens/customers_screen.dart';
import 'features/orders/screens/billing_screen.dart';
import 'features/orders/screens/order_details_screen.dart';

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

class ChakkiFlowApp extends StatelessWidget {
  const ChakkiFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ChakkiFlow',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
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
    return Scaffold(
      body: IndexedStack(index: selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Customers',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Reports',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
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
    final dashboardAsync = ref.watch(dashboardOverviewProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ChakkiFlow', style: TextStyle(fontWeight: FontWeight.bold)),
            Text('چکی فلو', style: TextStyle(fontSize: 12)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Dashboard',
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
                const Text(
                  'Unable to load business overview',
                  style: TextStyle(fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const Text(
                  'کاروبار کا خلاصہ لوڈ نہیں ہو سکا',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () {
                    ref.invalidate(dashboardOverviewProvider);
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try Again / دوبارہ کوشش کریں'),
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
                  const Text(
                    'Business Overview',
                    style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
                  ),
                  const Text(
                    'کاروبار کا خلاصہ',
                    style: TextStyle(color: Colors.grey, fontSize: 15),
                  ),
                  const SizedBox(height: 20),
                  _SummaryCard(
                    title: "Today's Processing Charges",
                    urduTitle: 'آج کے پسائی کے چارجز',
                    value: _formatMoney(data.todayChargesInPaisa),
                    icon: Icons.account_balance_wallet_outlined,
                    color: AppTheme.primaryGreen,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _SmallSummaryCard(
                          title: "Today's Orders",
                          urduTitle: 'آج کے آرڈرز',
                          value: data.todayOrders.toString(),
                          icon: Icons.receipt_long,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SmallSummaryCard(
                          title: 'Customers',
                          urduTitle: 'گاہک',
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
                          title: 'Pending Deliveries',
                          urduTitle: 'باقی ڈیلیوریز',
                          value: data.pendingDeliveries.toString(),
                          icon: Icons.pending_actions,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SmallSummaryCard(
                          title: 'Outstanding',
                          urduTitle: 'باقی ادائیگی',
                          value: _formatMoney(data.outstandingInPaisa),
                          icon: Icons.money_off,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Quick Actions',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                  const Text('فوری کام', style: TextStyle(color: Colors.grey)),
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
                      label: const Text(
                        'New Order  |  نیا آرڈر',
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _ActionCard(
                          title: 'Products',
                          urduTitle: 'اشیاء',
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
                          title: 'View Orders',
                          urduTitle: 'آرڈرز دیکھیں',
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
                  const Text(
                    'Recent Activity',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                  const Text(
                    'حالیہ سرگرمیاں',
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 12),
                  if (data.recentOrders.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Center(
                          child: Column(
                            children: const [
                              Icon(
                                Icons.inbox_outlined,
                                size: 38,
                                color: Colors.grey,
                              ),
                              SizedBox(height: 8),
                              Text('No orders yet'),
                              Text(
                                'ابھی کوئی آرڈر موجود نہیں',
                                style: TextStyle(color: Colors.grey),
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
  final String urduTitle;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryCard({
    required this.title,
    required this.urduTitle,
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
                  Text(urduTitle, style: const TextStyle(color: Colors.grey)),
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
  final String urduTitle;
  final String value;
  final IconData icon;

  const _SmallSummaryCard({
    required this.title,
    required this.urduTitle,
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
            Text(urduTitle, style: const TextStyle(color: Colors.grey)),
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
  final String urduTitle;
  final IconData icon;
  final VoidCallback onTap;

  const _ActionCard({
    required this.title,
    required this.urduTitle,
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
              Text(
                urduTitle,
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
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
    final ordersAsync = ref.watch(ordersHistoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Order History',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text('آرڈرز کی تفصیلات', style: TextStyle(fontSize: 12)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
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
                const Text(
                  'Unable to load orders',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const Text(
                  'آرڈرز لوڈ نہیں ہو سکے',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(ordersHistoryProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try Again / دوبارہ کوشش کریں'),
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
                children: const [
                  SizedBox(height: 150),
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 64,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 16),
                  Center(
                    child: Text(
                      'No orders yet',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Center(
                    child: Text(
                      'ابھی کوئی آرڈر موجود نہیں',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                  SizedBox(height: 8),
                  Center(
                    child: Text(
                      'New grain intakes will appear here.',
                      style: TextStyle(color: Colors.grey),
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
                  '${orders.length} order(s) / کل آرڈرز',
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

          // Refresh both providers when returning from order details.
          // This covers edited and deleted orders.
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
                label: 'Customer / گاہک',
                value: order.customerName ?? 'Walk-in Customer / عام گاہک',
              ),
              const SizedBox(height: 10),
              _OrderInfoRow(
                icon: Icons.calendar_today_outlined,
                label: 'Date / تاریخ',
                value: _formatDate(order.createdAt),
              ),
              const SizedBox(height: 10),
              _OrderInfoRow(
                icon: Icons.account_balance_wallet_outlined,
                label: 'Total Charges / کل چارجز',
                value: _formatMoney(order.totalInPaisa),
              ),
              const SizedBox(height: 12),
              const Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View Details / تفصیلات دیکھیں',
                      style: TextStyle(
                        color: AppTheme.primaryGreen,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(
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
    final label = switch (status) {
      'Received' => 'Received / موصول',
      'Processing' => 'Processing / پسائی جاری',
      'Ready' => 'Ready / تیار',
      'Delivered' => 'Delivered / حوالے کر دیا',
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

String _formatMoney(int paisa) {
  return 'Rs. ${(paisa / 100).toStringAsFixed(2)}';
}

String _formatDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final year = date.year.toString();

  return '$day/$month/$year';
}

// ============================================================
// REPORTS SCREEN
// ============================================================

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _PlaceholderScreen(
      title: 'Reports',
      urduTitle: 'رپورٹس',
      icon: Icons.bar_chart,
      description: 'Monthly business reports will appear here.',
      urduDescription: 'ماہانہ کاروباری رپورٹس یہاں ہوں گی۔',
    );
  }
}

// ============================================================
// SETTINGS SCREEN
// ============================================================

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _PlaceholderScreen(
      title: 'Settings',
      urduTitle: 'ترتیبات',
      icon: Icons.settings,
      description: 'Manage rates, printer and backups here.',
      urduDescription: 'ریٹس، پرنٹر اور بیک اپ کی ترتیبات۔',
    );
  }
}

// ============================================================
// REUSABLE PLACEHOLDER SCREEN
// ============================================================

class _PlaceholderScreen extends StatelessWidget {
  final String title;
  final String urduTitle;
  final String description;
  final String urduDescription;
  final IconData icon;

  const _PlaceholderScreen({
    required this.title,
    required this.urduTitle,
    required this.description,
    required this.urduDescription,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title),
            Text(urduTitle, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 54, color: AppTheme.primaryGreen),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(urduTitle),
              const SizedBox(height: 8),
              Text(description, textAlign: TextAlign.center),
              Text(
                urduDescription,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
