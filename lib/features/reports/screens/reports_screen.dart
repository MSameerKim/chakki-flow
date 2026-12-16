import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../services/report_export_service.dart';

// REPORT DATA

class ReportsData {
  final int totalOrders;
  final int processingChargesInPaisa;
  final int paymentsReceivedInPaisa;
  final int currentOutstandingInPaisa;
  final int totalGrainWeightGrams;
  final int deliveredOrders;
  final int receivedOrders;
  final int processingOrders;
  final int readyOrders;

  const ReportsData({
    required this.totalOrders,
    required this.processingChargesInPaisa,
    required this.paymentsReceivedInPaisa,
    required this.currentOutstandingInPaisa,
    required this.totalGrainWeightGrams,
    required this.deliveredOrders,
    required this.receivedOrders,
    required this.processingOrders,
    required this.readyOrders,
  });
}

// REPORT PROVIDER

final reportsDataProvider = FutureProvider.autoDispose
    .family<ReportsData, String>((ref, periodKey) async {
      final database = ref.watch(appDatabaseProvider);

      final parts = periodKey.split('|');
      final startParts = parts[0].split('-').map(int.parse).toList();
      final endParts = parts[1].split('-').map(int.parse).toList();

      final startDate = DateTime(startParts[0], startParts[1], startParts[2]);

      final endDateExclusive = DateTime(
        endParts[0],
        endParts[1],
        endParts[2] + 1,
      );

      final allOrders = await database.getAllOrders();

      var totalOrders = 0;
      var processingCharges = 0;
      var paymentsReceived = 0;
      var currentOutstanding = 0;
      var grainWeight = 0;
      var deliveredOrders = 0;
      var receivedOrders = 0;
      var processingOrders = 0;
      var readyOrders = 0;

      for (final order in allOrders) {
        final orderPayments = await database.getPaymentsForOrder(order.id);

        // Payments are included according to their actual payment date.
        for (final payment in orderPayments) {
          if (!payment.paidAt.isBefore(startDate) &&
              payment.paidAt.isBefore(endDateExclusive)) {
            paymentsReceived += payment.amountInPaisa;
          }
        }

        // Outstanding is the current balance across all orders.
        currentOutstanding += await database.getOutstandingBalanceInPaisa(
          order.id,
        );

        // Order-based figures use the order creation date.
        final isInPeriod =
            !order.createdAt.isBefore(startDate) &&
            order.createdAt.isBefore(endDateExclusive);

        if (!isInPeriod) continue;

        totalOrders++;
        processingCharges += order.totalInPaisa;

        switch (order.processingStatus) {
          case 'Received':
            receivedOrders++;
            break;
          case 'Processing':
            processingOrders++;
            break;
          case 'Ready':
            readyOrders++;
            break;
          case 'Delivered':
            deliveredOrders++;
            break;
        }

        final items = await database.getOrderItems(order.id);

        for (final item in items) {
          grainWeight += item.quantityGrams;
        }
      }

      return ReportsData(
        totalOrders: totalOrders,
        processingChargesInPaisa: processingCharges,
        paymentsReceivedInPaisa: paymentsReceived,
        currentOutstandingInPaisa: currentOutstanding,
        totalGrainWeightGrams: grainWeight,
        deliveredOrders: deliveredOrders,
        receivedOrders: receivedOrders,
        processingOrders: processingOrders,
        readyOrders: readyOrders,
      );
    });

// REPORTS SCREEN

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  late DateTimeRange selectedRange;

  bool _isExporting = false;

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();

    selectedRange = DateTimeRange(
      start: DateTime(now.year, now.month, 1),
      end: DateTime(now.year, now.month, now.day),
    );
  }

  String get periodKey {
    String format(DateTime date) {
      final year = date.year.toString().padLeft(4, '0');
      final month = date.month.toString().padLeft(2, '0');
      final day = date.day.toString().padLeft(2, '0');

      return '$year-$month-$day';
    }

    return '${format(selectedRange.start)}|${format(selectedRange.end)}';
  }

  Future<void> _selectDateRange() async {
    final now = DateTime.now();

    final result = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: selectedRange,
      helpText: 'Select report period / رپورٹ کی مدت',
    );

    if (result != null && mounted) {
      setState(() {
        selectedRange = result;
      });
    }
  }

  void _refreshReport() {
    ref.invalidate(reportsDataProvider(periodKey));
  }

  Future<void> _exportReport(ReportsData data, String format) async {
    if (_isExporting) return;

    setState(() {
      _isExporting = true;
    });

    try {
      final parameters = {
        'startDate': selectedRange.start,
        'endDate': selectedRange.end,
        'totalOrders': data.totalOrders,
        'processingCharges': data.processingChargesInPaisa,
        'paymentsReceived': data.paymentsReceivedInPaisa,
        'currentOutstanding': data.currentOutstandingInPaisa,
        'grainWeight': data.totalGrainWeightGrams,
        'deliveredOrders': data.deliveredOrders,
        'receivedOrders': data.receivedOrders,
        'processingOrders': data.processingOrders,
        'readyOrders': data.readyOrders,
      };

      if (format == 'PDF') {
        await ReportExportService.exportPdf(
          startDate: parameters['startDate'] as DateTime,
          endDate: parameters['endDate'] as DateTime,
          totalOrders: parameters['totalOrders'] as int,
          processingCharges: parameters['processingCharges'] as int,
          paymentsReceived: parameters['paymentsReceived'] as int,
          currentOutstanding: parameters['currentOutstanding'] as int,
          grainWeight: parameters['grainWeight'] as int,
          deliveredOrders: parameters['deliveredOrders'] as int,
          receivedOrders: parameters['receivedOrders'] as int,
          processingOrders: parameters['processingOrders'] as int,
          readyOrders: parameters['readyOrders'] as int,
        );
      } else if (format == 'Excel') {
        await ReportExportService.exportExcel(
          startDate: parameters['startDate'] as DateTime,
          endDate: parameters['endDate'] as DateTime,
          totalOrders: parameters['totalOrders'] as int,
          processingCharges: parameters['processingCharges'] as int,
          paymentsReceived: parameters['paymentsReceived'] as int,
          currentOutstanding: parameters['currentOutstanding'] as int,
          grainWeight: parameters['grainWeight'] as int,
          deliveredOrders: parameters['deliveredOrders'] as int,
          receivedOrders: parameters['receivedOrders'] as int,
          processingOrders: parameters['processingOrders'] as int,
          readyOrders: parameters['readyOrders'] as int,
        );
      } else if (format == 'CSV') {
        await ReportExportService.exportCsv(
          startDate: parameters['startDate'] as DateTime,
          endDate: parameters['endDate'] as DateTime,
          totalOrders: parameters['totalOrders'] as int,
          processingCharges: parameters['processingCharges'] as int,
          paymentsReceived: parameters['paymentsReceived'] as int,
          currentOutstanding: parameters['currentOutstanding'] as int,
          grainWeight: parameters['grainWeight'] as int,
          deliveredOrders: parameters['deliveredOrders'] as int,
          receivedOrders: parameters['receivedOrders'] as int,
          processingOrders: parameters['processingOrders'] as int,
          readyOrders: parameters['readyOrders'] as int,
        );
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$format report export process completed.')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not export $format report: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isExporting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reportAsync = ref.watch(reportsDataProvider(periodKey));

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Reports'),
            Text('رپورٹس', style: TextStyle(fontSize: 12)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _refreshReport,
            tooltip: 'Refresh report',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _refreshReport();
          await ref.read(reportsDataProvider(periodKey).future);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildPeriodSelector(),
            const SizedBox(height: 20),
            reportAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, stack) => _buildError(error),
              data: (data) => _buildReport(data),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodSelector() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Report Period / رپورٹ کی مدت',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.calendar_month, color: AppTheme.primaryGreen),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${_formatDate(selectedRange.start)} - '
                    '${_formatDate(selectedRange.end)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                OutlinedButton(
                  onPressed: _selectDateRange,
                  child: const Text('Change'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReport(ReportsData data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Financial Summary / مالی خلاصہ',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        _ReportMetricCard(
          title: 'Processing Charges',
          subtitle: 'پروسیسنگ چارجز',
          value: _formatMoney(data.processingChargesInPaisa),
          icon: Icons.receipt_long,
        ),
        _ReportMetricCard(
          title: 'Payments Received',
          subtitle: 'وصول شدہ ادائیگیاں',
          value: _formatMoney(data.paymentsReceivedInPaisa),
          icon: Icons.payments,
        ),
        _ReportMetricCard(
          title: 'Current Outstanding',
          subtitle: 'بقایا رقم',
          value: _formatMoney(data.currentOutstandingInPaisa),
          icon: Icons.account_balance_wallet,
        ),
        const SizedBox(height: 20),
        const Text(
          'Business Activity / کاروباری سرگرمیاں',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        _ReportMetricCard(
          title: 'Total Orders',
          subtitle: 'کل آرڈرز',
          value: data.totalOrders.toString(),
          icon: Icons.shopping_bag,
        ),
        _ReportMetricCard(
          title: 'Grain Received',
          subtitle: 'وصول شدہ اناج',
          value: '${(data.totalGrainWeightGrams / 1000).toStringAsFixed(2)} kg',
          icon: Icons.scale,
        ),
        _ReportMetricCard(
          title: 'Delivered Orders',
          subtitle: 'ڈیلیور کیے گئے آرڈرز',
          value: data.deliveredOrders.toString(),
          icon: Icons.check_circle_outline,
        ),
        const SizedBox(height: 20),
        const Text(
          'Order Status / آرڈر کی صورتحال',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _StatusRow(
                  label: 'Received / موصول شدہ',
                  count: data.receivedOrders,
                ),
                const Divider(),
                _StatusRow(
                  label: 'Processing / زیرِ تیاری',
                  count: data.processingOrders,
                ),
                const Divider(),
                _StatusRow(label: 'Ready / تیار', count: data.readyOrders),
                const Divider(),
                _StatusRow(
                  label: 'Delivered / ڈیلیور',
                  count: data.deliveredOrders,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Export Report / رپورٹ ڈاؤن لوڈ کریں',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose a format to export this report.',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isExporting
                        ? null
                        : () => _exportReport(data, 'PDF'),
                    icon: const Icon(Icons.picture_as_pdf),
                    label: Text(_isExporting ? 'Preparing...' : 'Export PDF'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _isExporting
                        ? null
                        : () => _exportReport(data, 'Excel'),
                    icon: const Icon(Icons.table_chart),
                    label: const Text('Export Excel'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _isExporting
                        ? null
                        : () => _exportReport(data, 'CSV'),
                    icon: const Icon(Icons.description),
                    label: const Text('Export CSV'),
                  ),
                ),
                if (_isExporting) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Note: Outstanding is the current balance across all orders, '
          'not just the selected period.',
          style: TextStyle(fontSize: 12, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildError(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.error_outline, size: 40, color: Colors.red),
            const SizedBox(height: 12),
            const Text('Could not load reports.'),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _refreshReport,
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}

// REUSABLE REPORT CARD

class _ReportMetricCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String value;
  final IconData icon;

  const _ReportMetricCard({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.primaryGreen.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppTheme.primaryGreen, size: 25),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.darkGreen,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ORDER STATUS ROW

class _StatusRow extends StatelessWidget {
  final String label;
  final int count;

  const _StatusRow({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            count.toString(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

// FORMATTING

String _formatMoney(int paisa) {
  return 'Rs. ${(paisa / 100).toStringAsFixed(2)}';
}

String _formatDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');

  return '$day/$month/${date.year}';
}
