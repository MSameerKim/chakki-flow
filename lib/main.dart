import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/products/screens/product_screen.dart';
import 'features/customers/screens/customers_screen.dart';
import 'features/orders/screens/billing_screen.dart';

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

// HOME DASHBOARD

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
            onPressed: () {},
            icon: const Icon(Icons.notifications_none),
            tooltip: 'Notifications',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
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

            // Today's sales
            _SummaryCard(
              title: "Today's Sales",
              urduTitle: 'آج کی فروخت',
              value: 'Rs. 0',
              icon: Icons.account_balance_wallet_outlined,
              color: AppTheme.primaryGreen,
            ),
            const SizedBox(height: 12),

            // Orders
            Row(
              children: const [
                Expanded(
                  child: _SmallSummaryCard(
                    title: 'Orders',
                    urduTitle: 'آرڈرز',
                    value: '0',
                    icon: Icons.receipt_long,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: _SmallSummaryCard(
                    title: 'Customers',
                    urduTitle: 'گاہک',
                    value: '0',
                    icon: Icons.people_outline,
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
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const BillingScreen(),
                    ),
                  );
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
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const ProductScreen(),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ActionCard(
                    title: 'View Orders',
                    urduTitle: 'آرڈرز دیکھیں',
                    icon: Icons.history,
                    onTap: () => _showComingSoon(context, 'Orders'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 28),

            const Text(
              'Recent Activity',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const Text('حالیہ سرگرمیاں', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Column(
                    children: const [
                      Icon(Icons.inbox_outlined, size: 38, color: Colors.grey),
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
            ),
          ],
        ),
      ),
    );
  }
}

// LARGE SUMMARY CARD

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

// SMALL SUMMARY CARD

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

// QUICK ACTION CARD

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

// PLACEHOLDER SCREENS

class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _PlaceholderScreen(
      title: 'Orders',
      urduTitle: 'آرڈرز',
      icon: Icons.receipt_long,
      description: 'Your order history will appear here.',
      urduDescription: 'آپ کے آرڈرز یہاں دکھائے جائیں گے۔',
    );
  }
}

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

// REUSABLE PLACEHOLDER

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

void _showComingSoon(BuildContext context, String feature) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text('$feature module is coming soon.')));
}
