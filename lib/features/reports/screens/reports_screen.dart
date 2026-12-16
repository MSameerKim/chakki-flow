import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../services/report_export_service.dart';

// LOCALIZATION

String _localized(BuildContext context, String english, String urdu) {
  return Localizations.localeOf(context).languageCode == 'ur' ? urdu : english;
}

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

  bool get isUrdu => Localizations.localeOf(context).languageCode == 'ur';

  String _t(String english, String urdu) {
    return isUrdu ? urdu : english;
  }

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
      helpText: _t('Select report period', 'رپورٹ کی مدت منتخب کریں'),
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

      final exportIsUrdu = Localizations.localeOf(context).languageCode == 'ur';

      if (format == 'PDF') {
        await ReportExportService.exportPdf(
          isUrdu: exportIsUrdu,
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
          isUrdu: exportIsUrdu,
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
          isUrdu: exportIsUrdu,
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
        SnackBar(
          content: Text(
            _t(
              '$format report export process completed.',
              'رپورٹ $format فارمیٹ میں ایکسپورٹ ہو گئی۔',
            ),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t(
              'Could not export $format report. Please try again.',
              '$format رپورٹ ایکسپورٹ نہیں ہو سکی۔ براہِ کرم دوبارہ کوشش کریں۔',
            ),
          ),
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
        title: Text(_t('Reports', 'رپورٹس')),
        actions: [
          IconButton(
            onPressed: _refreshReport,
            tooltip: _t('Refresh report', 'رپورٹ تازہ کریں'),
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
              error: (_, _) => _buildError(),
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
            Text(
              _t('Report Period', 'رپورٹ کی مدت'),
              style: const TextStyle(fontWeight: FontWeight.bold),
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
                  child: Text(_t('Change', 'تبدیل کریں')),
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
        _sectionHeading('Financial Summary', 'مالی خلاصہ'),
        const SizedBox(height: 12),
        _ReportMetricCard(
          title: 'Processing Charges',
          urduTitle: 'پسائی کے چارجز',
          value: _formatMoney(data.processingChargesInPaisa, isUrdu),
          icon: Icons.receipt_long,
        ),
        _ReportMetricCard(
          title: 'Payments Received',
          urduTitle: 'وصول شدہ ادائیگیاں',
          value: _formatMoney(data.paymentsReceivedInPaisa, isUrdu),
          icon: Icons.payments,
        ),
        _ReportMetricCard(
          title: 'Current Outstanding',
          urduTitle: 'موجودہ بقایا رقم',
          value: _formatMoney(data.currentOutstandingInPaisa, isUrdu),
          icon: Icons.account_balance_wallet,
        ),
        const SizedBox(height: 20),

        _sectionHeading('Business Activity', 'کاروباری سرگرمیاں'),
        const SizedBox(height: 12),
        _ReportMetricCard(
          title: 'Total Orders',
          urduTitle: 'کل آرڈرز',
          value: data.totalOrders.toString(),
          icon: Icons.shopping_bag,
        ),
        _ReportMetricCard(
          title: 'Grain Received',
          urduTitle: 'وصول شدہ اناج',
          value:
              '${(data.totalGrainWeightGrams / 1000).toStringAsFixed(2)} ${_t('kg', 'کلوگرام')}',
          icon: Icons.scale,
        ),
        _ReportMetricCard(
          title: 'Delivered Orders',
          urduTitle: 'حوالے کیے گئے آرڈرز',
          value: data.deliveredOrders.toString(),
          icon: Icons.check_circle_outline,
        ),
        const SizedBox(height: 20),

        _sectionHeading('Order Status', 'آرڈر کی صورتحال'),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _StatusRow(
                  label: _t('Received', 'موصول شدہ'),
                  count: data.receivedOrders,
                ),
                const Divider(),
                _StatusRow(
                  label: _t('Processing', 'زیرِ تیاری'),
                  count: data.processingOrders,
                ),
                const Divider(),
                _StatusRow(label: _t('Ready', 'تیار'), count: data.readyOrders),
                const Divider(),
                _StatusRow(
                  label: _t('Delivered', 'حوالے کر دیا گیا'),
                  count: data.deliveredOrders,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),

        _sectionHeading('Export Report', 'رپورٹ ایکسپورٹ کریں'),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _t(
                    'Choose a format to export this report.',
                    'رپورٹ ایکسپورٹ کرنے کے لیے فارمیٹ منتخب کریں۔',
                  ),
                  style: const TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isExporting
                        ? null
                        : () => _exportReport(data, 'PDF'),
                    icon: const Icon(Icons.picture_as_pdf),
                    label: Text(
                      _isExporting
                          ? _t('Preparing...', 'تیاری ہو رہی ہے...')
                          : _t('Export PDF', 'PDF ایکسپورٹ کریں'),
                    ),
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
                    label: Text(_t('Export Excel', 'Excel ایکسپورٹ کریں')),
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
                    label: Text(_t('Export CSV', 'CSV ایکسپورٹ کریں')),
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
        Text(
          _t(
            'Note: Outstanding is the current balance across all orders, not just the selected period.',
            'نوٹ: بقایا رقم تمام آرڈرز کا موجودہ بیلنس ہے، صرف منتخب مدت کے آرڈرز کا نہیں۔',
          ),
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _sectionHeading(String english, String urdu) {
    return Text(
      _t(english, urdu),
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.error_outline, size: 40, color: Colors.red),
            const SizedBox(height: 12),
            Text(
              _t(
                'Could not load reports. Please try again.',
                'رپورٹس لوڈ نہیں ہو سکیں۔ براہِ کرم دوبارہ کوشش کریں۔',
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _refreshReport,
              icon: const Icon(Icons.refresh),
              label: Text(_t('Try Again', 'دوبارہ کوشش کریں')),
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
  final String urduTitle;
  final String value;
  final IconData icon;

  const _ReportMetricCard({
    required this.title,
    required this.urduTitle,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final localizedTitle = _localized(context, title, urduTitle);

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
              child: Text(
                localizedTitle,
                style: const TextStyle(fontWeight: FontWeight.w600),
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

String _formatMoney(int paisa, bool isUrdu) {
  final amount = (paisa / 100).toStringAsFixed(2);
  return isUrdu ? 'روپے $amount' : 'Rs. $amount';
}

String _formatDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');

  return '$day/$month/${date.year}';
}
