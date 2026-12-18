import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../printer/services/receipt_print_service.dart';
import 'edit_order_screen.dart';

String _localized(BuildContext context, String english, String urdu) {
  final isUrdu = Localizations.localeOf(context).languageCode == 'ur';
  return isUrdu ? urdu : english;
}

String _money(BuildContext context, int paisa) {
  final amount = (paisa / 100).toStringAsFixed(2);
  return _localized(context, 'Rs. $amount', 'روپے $amount');
}

String _weight(BuildContext context, int grams) {
  final amount = (grams / 1000).toStringAsFixed(2);
  return _localized(context, '$amount kg', '$amount کلوگرام');
}

// PRINT ORDER RECEIPT

Future<void> _printOrderReceipt(
  BuildContext context,
  WidgetRef ref,
  int orderId,
) async {
  try {
    final database = ref.read(appDatabaseProvider);

    await ReceiptPrintService.instance.printOrderReceipt(
      database: database,
      orderId: orderId,
      isUrdu: Localizations.localeOf(context).languageCode == 'ur',
    );

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _localized(
            context,
            'Order receipt printed successfully.',
            'آرڈر کی رسید کامیابی سے پرنٹ ہو گئی۔',
          ),
        ),
      ),
    );
  } catch (error) {
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _localized(
            context,
            'Unable to print order receipt. Check printer settings and connection.',
            'آرڈر کی رسید پرنٹ نہیں ہو سکی۔ پرنٹر کی سیٹنگز اور کنکشن چیک کریں۔',
          ),
        ),
        duration: const Duration(seconds: 5),
      ),
    );
  }
}

// PRINT PAYMENT RECEIPT

Future<void> _printPaymentReceipt(
  BuildContext context,
  WidgetRef ref, {
  required int orderId,
  required int paymentId,
}) async {
  try {
    final database = ref.read(appDatabaseProvider);

    await ReceiptPrintService.instance.printPaymentReceipt(
      database: database,
      orderId: orderId,
      paymentId: paymentId,
      isUrdu: Localizations.localeOf(context).languageCode == 'ur',
    );

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _localized(
            context,
            'Payment receipt printed successfully.',
            'ادائیگی کی رسید کامیابی سے پرنٹ ہو گئی۔',
          ),
        ),
      ),
    );
  } catch (error) {
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _localized(
            context,
            'Unable to print payment receipt. Check printer settings and connection.',
            'ادائیگی کی رسید پرنٹ نہیں ہو سکی۔ پرنٹر کی سیٹنگز اور کنکشن چیک کریں۔',
          ),
        ),
        duration: const Duration(seconds: 5),
      ),
    );
  }
}

// ORDER DETAILS PROVIDERS

final orderDetailsProvider = FutureProvider.autoDispose.family<Order?, int>((
  ref,
  orderId,
) async {
  final database = ref.watch(appDatabaseProvider);
  return database.getOrderById(orderId);
});

final orderItemsDetailsProvider = FutureProvider.autoDispose
    .family<List<OrderItem>, int>((ref, orderId) async {
      final database = ref.watch(appDatabaseProvider);
      return database.getOrderItems(orderId);
    });

final orderPaymentsProvider = FutureProvider.autoDispose
    .family<List<Payment>, int>((ref, orderId) async {
      final database = ref.watch(appDatabaseProvider);
      return database.getPaymentsForOrder(orderId);
    });

// PAYMENT SUMMARY MODEL

class OrderPaymentSummary {
  final int totalPaidInPaisa;
  final int outstandingInPaisa;
  final String paymentStatus;

  const OrderPaymentSummary({
    required this.totalPaidInPaisa,
    required this.outstandingInPaisa,
    required this.paymentStatus,
  });
}

// PAYMENT SUMMARY PROVIDER

final orderPaymentSummaryProvider = FutureProvider.autoDispose
    .family<OrderPaymentSummary, int>((ref, orderId) async {
      final database = ref.watch(appDatabaseProvider);

      final totalPaid = await database.getTotalPaidInPaisa(orderId);
      final outstanding = await database.getOutstandingBalanceInPaisa(orderId);
      final status = await database.getPaymentStatus(orderId);

      return OrderPaymentSummary(
        totalPaidInPaisa: totalPaid,
        outstandingInPaisa: outstanding,
        paymentStatus: status,
      );
    });

// ORDER DETAILS SCREEN

class OrderDetailsScreen extends ConsumerWidget {
  final int orderId;

  const OrderDetailsScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appDatabaseProvider);

    final orderAsync = ref.watch(orderDetailsProvider(orderId));
    final itemsAsync = ref.watch(orderItemsDetailsProvider(orderId));
    final paymentsAsync = ref.watch(orderPaymentsProvider(orderId));
    final paymentSummaryAsync = ref.watch(orderPaymentSummaryProvider(orderId));

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _localized(context, 'Order Details', 'آرڈر کی تفصیلات'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: orderAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => _ErrorView(
          message: _localized(
            context,
            'Unable to load order. Please try again.',
            'آرڈر لوڈ نہیں ہو سکا۔ براہ کرم دوبارہ کوشش کریں۔',
          ),
          onRetry: () => ref.invalidate(orderDetailsProvider(orderId)),
        ),
        data: (order) {
          if (order == null) {
            return Center(
              child: Text(
                _localized(context, 'Order not found', 'آرڈر نہیں ملا'),
                textAlign: TextAlign.center,
              ),
            );
          }

          return itemsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => _ErrorView(
              message: _localized(
                context,
                'Unable to load grain items. Please try again.',
                'اجناس لوڈ نہیں ہو سکیں۔ براہ کرم دوبارہ کوشش کریں۔',
              ),
              onRetry: () => ref.invalidate(orderItemsDetailsProvider(orderId)),
            ),
            data: (items) {
              return paymentsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => _ErrorView(
                  message: _localized(
                    context,
                    'Unable to load payments. Please try again.',
                    'ادائیگیاں لوڈ نہیں ہو سکیں۔ براہ کرم دوبارہ کوشش کریں۔',
                  ),
                  onRetry: () => ref.invalidate(orderPaymentsProvider(orderId)),
                ),
                data: (payments) {
                  return paymentSummaryAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (error, stackTrace) => _ErrorView(
                      message: _localized(
                        context,
                        'Unable to calculate payment summary. Please try again.',
                        'ادائیگی کا حساب نہیں ہو سکا۔ براہ کرم دوبارہ کوشش کریں۔',
                      ),
                      onRetry: () {
                        ref.invalidate(orderPaymentSummaryProvider(orderId));
                      },
                    ),
                    data: (paymentSummary) {
                      return _OrderDetailsContent(
                        order: order,
                        items: items,
                        payments: payments,
                        paymentSummary: paymentSummary,
                        onPrintOrder: () {
                          _printOrderReceipt(context, ref, order.id);
                        },
                        onEdit: () async {
                          final updated = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => EditOrderScreen(orderId: orderId),
                            ),
                          );

                          if (updated == true) {
                            ref.invalidate(orderDetailsProvider(orderId));
                            ref.invalidate(orderItemsDetailsProvider(orderId));
                            ref.invalidate(
                              orderPaymentSummaryProvider(orderId),
                            );
                          }
                        },
                        onDelete: () async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: Text(
                                _localized(
                                  dialogContext,
                                  'Delete Order',
                                  'آرڈر حذف کریں',
                                ),
                              ),
                              content: Text(
                                _localized(
                                  dialogContext,
                                  'Are you sure you want to delete '
                                      '${order.invoiceNumber}?\n\n'
                                      'This action cannot be undone.',
                                  'کیا آپ واقعی آرڈر '
                                      '${order.invoiceNumber} حذف کرنا چاہتے ہیں؟\n\n'
                                      'یہ عمل واپس نہیں کیا جا سکتا۔',
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () {
                                    Navigator.pop(dialogContext, false);
                                  },
                                  child: Text(
                                    _localized(
                                      dialogContext,
                                      'Cancel',
                                      'منسوخ کریں',
                                    ),
                                  ),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.red,
                                  ),
                                  onPressed: () {
                                    Navigator.pop(dialogContext, true);
                                  },
                                  child: Text(
                                    _localized(
                                      dialogContext,
                                      'Delete',
                                      'حذف کریں',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );

                          if (confirmed != true) return;

                          try {
                            final database = ref.read(appDatabaseProvider);
                            await database.deleteOrder(orderId);

                            if (!context.mounted) return;

                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  _localized(
                                    context,
                                    'Order deleted successfully.',
                                    'آرڈر کامیابی سے حذف ہو گیا۔',
                                  ),
                                ),
                              ),
                            );

                            Navigator.pop(context, true);
                          } catch (error) {
                            if (!context.mounted) return;

                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  _localized(
                                    context,
                                    'Unable to delete order. Orders with payment records cannot be deleted.',
                                    'آرڈر حذف نہیں ہو سکا۔ ادائیگی کا ریکارڈ رکھنے والے آرڈر حذف نہیں کیے جا سکتے۔',
                                  ),
                                ),
                                duration: const Duration(seconds: 5),
                              ),
                            );
                          }
                        },
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

// ORDER DETAILS CONTENT

class _OrderDetailsContent extends ConsumerWidget {
  final Order order;
  final List<OrderItem> items;
  final List<Payment> payments;
  final OrderPaymentSummary paymentSummary;
  final VoidCallback onPrintOrder;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _OrderDetailsContent({
    required this.order,
    required this.items,
    required this.payments,
    required this.paymentSummary,
    required this.onPrintOrder,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totalGrainWeight = items.fold<int>(
      0,
      (total, item) => total + item.quantityGrams,
    );

    final isDelivered =
        order.processingStatus == 'Delivered' || order.deliveredAt != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.receipt_long,
                        color: AppTheme.primaryGreen,
                        size: 28,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          order.invoiceNumber,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _StatusChip(status: order.processingStatus),
                  const SizedBox(height: 14),
                  _ProcessingControls(order: order),
                  const Divider(height: 24),
                  _InfoRow(
                    label: _localized(context, 'Order Date', 'آرڈر کی تاریخ'),
                    value: _formatDateTime(order.createdAt),
                    icon: Icons.calendar_today_outlined,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onPrintOrder,
              icon: const Icon(Icons.print_outlined),
              label: Text(
                _localized(
                  context,
                  'Print Order Receipt',
                  'آرڈر رسید پرنٹ کریں',
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (!isDelivered)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(_localized(context, 'Edit', 'ترمیم کریں')),
                  ),
                ),
              if (!isDelivered) const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(_localized(context, 'Delete', 'حذف کریں')),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                ),
              ),
            ],
          ),
          if (isDelivered) ...[
            const SizedBox(height: 8),
            Text(
              _localized(
                context,
                'Delivered orders cannot be edited.',
                'حوالہ شدہ آرڈر میں ترمیم نہیں کی جا سکتی۔',
              ),
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
          const SizedBox(height: 20),
          _SectionHeading(
            title: 'Customer Information',
            urduTitle: 'گاہک کی معلومات',
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _InfoRow(
                    label: _localized(context, 'Customer', 'گاہک'),
                    value:
                        order.customerName ??
                        _localized(context, 'Walk-in Customer', 'عام گاہک'),
                    icon: Icons.person_outline,
                  ),
                  if (order.customerPhone != null &&
                      order.customerPhone!.isNotEmpty) ...[
                    const Divider(height: 22),
                    _InfoRow(
                      label: _localized(context, 'Phone', 'فون نمبر'),
                      value: order.customerPhone!,
                      icon: Icons.phone_outlined,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionHeading(
            title: 'Grain Intake (${items.length})',
            urduTitle: 'موصول شدہ اناج (${items.length})',
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _localized(
                    context,
                    'No grain items found.',
                    'کوئی اناج موجود نہیں۔',
                  ),
                ),
              ),
            )
          else
            ...items.asMap().entries.map((entry) {
              return _GrainItemCard(index: entry.key + 1, item: entry.value);
            }),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _InfoRow(
                label: _localized(
                  context,
                  'Total Grain Received',
                  'کل موصول شدہ اناج',
                ),
                value: _weight(context, totalGrainWeight),
                icon: Icons.scale_outlined,
                isHighlighted: true,
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionHeading(
            title: 'Charges Summary',
            urduTitle: 'چارجز کا خلاصہ',
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _InfoRow(
                    label: _localized(
                      context,
                      'Grain Processing Charges',
                      'پسائی کے چارجز',
                    ),
                    value: _money(
                      context,
                      items.fold<int>(
                        0,
                        (total, item) => total + item.lineTotalInPaisa,
                      ),
                    ),
                    icon: Icons.grain,
                  ),
                  const Divider(height: 22),
                  _InfoRow(
                    label: _localized(
                      context,
                      'Additional Charges',
                      'اضافی چارجز',
                    ),
                    value: _money(context, order.additionalChargesInPaisa),
                    icon: Icons.add_circle_outline,
                  ),
                  const Divider(height: 22),
                  _InfoRow(
                    label: _localized(context, 'Total Charges', 'کل چارجز'),
                    value: _money(context, order.totalInPaisa),
                    icon: Icons.account_balance_wallet_outlined,
                    isHighlighted: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionHeading(
            title: 'Payment Summary',
            urduTitle: 'ادائیگی کا خلاصہ',
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _localized(
                            context,
                            'Payment Status',
                            'ادائیگی کی صورتحال',
                          ),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      _PaymentStatusChip(status: paymentSummary.paymentStatus),
                    ],
                  ),
                  const Divider(height: 24),
                  _InfoRow(
                    label: _localized(context, 'Total Charges', 'کل رقم'),
                    value: _money(context, order.totalInPaisa),
                    icon: Icons.receipt_outlined,
                  ),
                  const Divider(height: 22),
                  _InfoRow(
                    label: _localized(context, 'Total Paid', 'کل ادا شدہ رقم'),
                    value: _money(context, paymentSummary.totalPaidInPaisa),
                    icon: Icons.check_circle_outline,
                  ),
                  const Divider(height: 22),
                  _InfoRow(
                    label: _localized(
                      context,
                      'Outstanding Balance',
                      'بقایا رقم',
                    ),
                    value: _money(context, paymentSummary.outstandingInPaisa),
                    icon: Icons.account_balance_wallet_outlined,
                    isHighlighted: true,
                  ),
                  if (paymentSummary.outstandingInPaisa > 0) ...[
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {
                          _showAddPaymentDialog(context, ref, order);
                        },
                        icon: const Icon(Icons.add_card),
                        label: Text(
                          _localized(
                            context,
                            'Add Payment',
                            'ادائیگی درج کریں',
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.verified,
                          color: AppTheme.primaryGreen,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _localized(
                            context,
                            'Fully Paid',
                            'مکمل ادائیگی ہو چکی ہے',
                          ),
                          style: const TextStyle(
                            color: AppTheme.primaryGreen,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionHeading(
            title: 'Payment History (${payments.length})',
            urduTitle: 'ادائیگیوں کی تفصیل (${payments.length})',
          ),
          const SizedBox(height: 10),
          if (payments.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.history, color: Colors.grey),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _localized(
                          context,
                          'No payments recorded yet.',
                          'ابھی تک کوئی ادائیگی درج نہیں ہوئی۔',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...payments.asMap().entries.map((entry) {
              final payment = entry.value;

              return _PaymentHistoryCard(
                payment: payment,
                index: entry.key + 1,
                onPrint: () {
                  _printPaymentReceipt(
                    context,
                    ref,
                    orderId: order.id,
                    paymentId: payment.id,
                  );
                },
              );
            }),
          if (order.deliveredAt != null) ...[
            const SizedBox(height: 20),
            _SectionHeading(
              title: 'Delivery Information',
              urduTitle: 'حوالگی کی معلومات',
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _InfoRow(
                      label: _localized(
                        context,
                        'Flour Returned',
                        'واپس کیا گیا آٹا',
                      ),
                      value: order.deliveredFlourWeightGrams == null
                          ? _localized(
                              context,
                              'Not recorded',
                              'درج نہیں کیا گیا',
                            )
                          : _weight(context, order.deliveredFlourWeightGrams!),
                      icon: Icons.inventory_2_outlined,
                    ),
                    const Divider(height: 22),
                    _InfoRow(
                      label: _localized(
                        context,
                        'Delivery Date',
                        'حوالگی کی تاریخ',
                      ),
                      value: _formatDateTime(order.deliveredAt!),
                      icon: Icons.event_available_outlined,
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          const Center(
            child: Text(
              'ChakkiFlow',
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

// PROCESSING STATUS CONTROLS

class _ProcessingControls extends ConsumerWidget {
  final Order order;

  const _ProcessingControls({required this.order});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDelivered =
        order.processingStatus == 'Delivered' || order.deliveredAt != null;

    if (isDelivered) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _localized(context, 'Processing Status', 'کام کی صورتحال'),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: order.processingStatus,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          items: [
            DropdownMenuItem(
              value: 'Received',
              child: Text(_localized(context, 'Received', 'موصول')),
            ),
            DropdownMenuItem(
              value: 'Processing',
              child: Text(_localized(context, 'Processing', 'پسائی جاری')),
            ),
            DropdownMenuItem(
              value: 'Ready',
              child: Text(_localized(context, 'Ready', 'تیار')),
            ),
          ],
          onChanged: (newStatus) async {
            if (newStatus == null || newStatus == order.processingStatus) {
              return;
            }

            try {
              final database = ref.read(appDatabaseProvider);

              await database.updateProcessingStatus(order.id, newStatus);

              ref.invalidate(orderDetailsProvider(order.id));

              if (!context.mounted) return;

              final statusLabel = switch (newStatus) {
                'Received' => _localized(context, 'Received', 'موصول'),
                'Processing' => _localized(context, 'Processing', 'پسائی جاری'),
                'Ready' => _localized(context, 'Ready', 'تیار'),
                _ => newStatus,
              };

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    _localized(
                      context,
                      'Status updated to $statusLabel',
                      'صورتحال تبدیل ہو کر $statusLabel ہو گئی',
                    ),
                  ),
                ),
              );
            } catch (error) {
              if (!context.mounted) return;

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    _localized(
                      context,
                      'Unable to update status. Please try again.',
                      'صورتحال تبدیل نہیں ہو سکی۔ براہ کرم دوبارہ کوشش کریں۔',
                    ),
                  ),
                  duration: const Duration(seconds: 5),
                ),
              );
            }
          },
        ),
        if (order.processingStatus == 'Ready') ...[
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                _showDeliveryDialog(context, ref, order);
              },
              icon: const Icon(Icons.local_shipping_outlined),
              label: Text(
                _localized(context, 'Mark as Delivered', 'حوالہ کر دیا گیا'),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// DELIVERY DIALOG

Future<void> _showDeliveryDialog(
  BuildContext context,
  WidgetRef ref,
  Order order,
) async {
  final weightController = TextEditingController();
  String? validationError;

  try {
    final deliveredWeight = await showDialog<double>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                _localized(
                  dialogContext,
                  'Complete Delivery',
                  'حوالگی مکمل کریں',
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_localized(dialogContext, 'Invoice', 'انوائس')}: ${order.invoiceNumber}',
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _localized(
                      dialogContext,
                      'Enter the actual weight of flour returned to the customer.',
                      'گاہک کو واپس کیے گئے آٹے کا اصل وزن درج کریں۔',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: weightController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: _localized(
                        dialogContext,
                        'Flour Returned (kg)',
                        'واپس کیا گیا آٹا (کلوگرام)',
                      ),
                      hintText: 'e.g. 24.50',
                      suffixText: _localized(dialogContext, 'kg', 'کلوگرام'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (validationError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      validationError!,
                      style: const TextStyle(color: Colors.red, fontSize: 13),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                  },
                  child: Text(
                    _localized(dialogContext, 'Cancel', 'منسوخ کریں'),
                  ),
                ),
                FilledButton(
                  onPressed: () {
                    final weight = double.tryParse(
                      weightController.text.trim(),
                    );

                    if (weight == null || !weight.isFinite || weight <= 0) {
                      setDialogState(() {
                        validationError = _localized(
                          dialogContext,
                          'Enter a valid weight greater than zero.',
                          'صفر سے زیادہ درست وزن درج کریں۔',
                        );
                      });
                      return;
                    }

                    Navigator.pop(dialogContext, weight);
                  },
                  child: Text(
                    _localized(
                      dialogContext,
                      'Confirm Delivery',
                      'حوالگی کی تصدیق کریں',
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (deliveredWeight == null) return;

    final weightInGrams = (deliveredWeight * 1000).round();

    if (weightInGrams <= 0) {
      throw ArgumentError('Delivery weight is too small.');
    }

    final database = ref.read(appDatabaseProvider);

    await database.deliverOrder(
      orderId: order.id,
      deliveredFlourWeightGrams: weightInGrams,
    );

    ref.invalidate(orderDetailsProvider(order.id));

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _localized(
            context,
            'Delivery completed successfully.',
            'حوالگی کامیابی سے مکمل ہو گئی۔',
          ),
        ),
      ),
    );
  } catch (error) {
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _localized(
            context,
            'Unable to complete delivery. Please try again.',
            'حوالگی مکمل نہیں ہو سکی۔ براہ کرم دوبارہ کوشش کریں۔',
          ),
        ),
        duration: const Duration(seconds: 5),
      ),
    );
  } finally {
    weightController.dispose();
  }
}

// ADD PAYMENT DIALOG

Future<void> _showAddPaymentDialog(
  BuildContext context,
  WidgetRef ref,
  Order order,
) async {
  // Capture the language before any asynchronous operation.
  final isUrdu = Localizations.localeOf(context).languageCode == 'ur';

  final amountController = TextEditingController();
  final noteController = TextEditingController();

  String? validationError;

  try {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                _localized(dialogContext, 'Add Payment', 'ادائیگی درج کریں'),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_localized(dialogContext, 'Invoice', 'انوائس')}: ${order.invoiceNumber}',
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_localized(dialogContext, 'Order Total', 'آرڈر کی کل رقم')}: '
                      '${_money(dialogContext, order.totalInPaisa)}',
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: _localized(
                          dialogContext,
                          'Payment Amount (Rs.)',
                          'ادائیگی کی رقم (روپے)',
                        ),
                        hintText: 'e.g. 1000',
                        border: const OutlineInputBorder(),
                        prefixText: _localized(dialogContext, 'Rs. ', 'روپے '),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: noteController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: _localized(
                          dialogContext,
                          'Note (Optional)',
                          'تفصیل (اختیاری)',
                        ),
                        hintText: _localized(
                          dialogContext,
                          'e.g. First installment',
                          'مثلاً پہلی قسط',
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    if (validationError != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        validationError!,
                        style: const TextStyle(color: Colors.red, fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext, false);
                  },
                  child: Text(
                    _localized(dialogContext, 'Cancel', 'منسوخ کریں'),
                  ),
                ),
                FilledButton(
                  onPressed: () {
                    final amount = double.tryParse(
                      amountController.text.trim(),
                    );

                    if (amount == null || !amount.isFinite || amount <= 0) {
                      setDialogState(() {
                        validationError = _localized(
                          dialogContext,
                          'Enter a valid payment amount greater than zero.',
                          'صفر سے زیادہ درست ادائیگی کی رقم درج کریں۔',
                        );
                      });
                      return;
                    }

                    Navigator.pop(dialogContext, true);
                  },
                  child: Text(
                    _localized(
                      dialogContext,
                      'Save Payment',
                      'ادائیگی محفوظ کریں',
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed != true) return;

    final amount = double.parse(amountController.text.trim());
    final amountInPaisa = (amount * 100).round();

    if (amountInPaisa <= 0) {
      throw ArgumentError('Payment amount is too small.');
    }

    final database = ref.read(appDatabaseProvider);

    final paymentId = await database.addPayment(
      orderId: order.id,
      amountInPaisa: amountInPaisa,
      note: noteController.text.trim().isEmpty
          ? null
          : noteController.text.trim(),
    );

    ref.invalidate(orderPaymentsProvider(order.id));
    ref.invalidate(orderPaymentSummaryProvider(order.id));

    // Payment is already saved. Printing is a separate operation.
    var printFailed = false;

    try {
      await ReceiptPrintService.instance.printPaymentReceipt(
        database: database,
        orderId: order.id,
        paymentId: paymentId,
        isUrdu: isUrdu,
        automatic: true,
      );
    } catch (_) {
      printFailed = true;
    }

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          printFailed
              ? _localized(
                  context,
                  'Payment saved, but receipt printing failed. You can reprint it from Payment History.',
                  'ادائیگی محفوظ ہو گئی، لیکن رسید پرنٹ نہیں ہو سکی۔ آپ ادائیگیوں کی تفصیل سے دوبارہ پرنٹ کر سکتے ہیں۔',
                )
              : _localized(
                  context,
                  'Payment saved successfully.',
                  'ادائیگی کامیابی سے محفوظ ہو گئی۔',
                ),
        ),
        duration: const Duration(seconds: 5),
      ),
    );
  } catch (error) {
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _localized(
            context,
            'Unable to save payment. Please check the amount and try again.',
            'ادائیگی محفوظ نہیں ہو سکی۔ رقم چیک کریں اور دوبارہ کوشش کریں۔',
          ),
        ),
        duration: const Duration(seconds: 5),
      ),
    );
  } finally {
    amountController.dispose();
    noteController.dispose();
  }
}

// PAYMENT HISTORY CARD

class _PaymentHistoryCard extends StatelessWidget {
  final Payment payment;
  final int index;
  final VoidCallback onPrint;

  const _PaymentHistoryCard({
    required this.payment,
    required this.index,
    required this.onPrint,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: AppTheme.primaryGreen.withValues(
                    alpha: 0.10,
                  ),
                  child: Text(
                    '$index',
                    style: const TextStyle(
                      color: AppTheme.primaryGreen,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _localized(
                      context,
                      'Payment Received',
                      'ادائیگی موصول ہوئی',
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  _money(context, payment.amountInPaisa),
                  style: const TextStyle(
                    color: AppTheme.primaryGreen,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
            const Divider(height: 22),
            _InfoRow(
              label: _localized(context, 'Payment Date', 'ادائیگی کی تاریخ'),
              value: _formatDateTime(payment.paidAt),
              icon: Icons.calendar_today_outlined,
            ),
            if (payment.note != null && payment.note!.isNotEmpty) ...[
              const SizedBox(height: 12),
              _InfoRow(
                label: _localized(context, 'Note', 'تفصیل'),
                value: payment.note!,
                icon: Icons.notes_outlined,
              ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: onPrint,
                icon: const Icon(Icons.print_outlined, size: 18),
                label: Text(
                  _localized(context, 'Print Receipt', 'رسید پرنٹ کریں'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// GRAIN ITEM CARD

class _GrainItemCard extends StatelessWidget {
  final int index;
  final OrderItem item;

  const _GrainItemCard({required this.index, required this.item});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: AppTheme.primaryGreen.withValues(
                    alpha: 0.10,
                  ),
                  child: Text(
                    '$index',
                    style: const TextStyle(
                      color: AppTheme.primaryGreen,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.productName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            _InfoRow(
              label: _localized(context, 'Grain Received', 'موصول شدہ اناج'),
              value: _weight(context, item.quantityGrams),
              icon: Icons.scale_outlined,
            ),
            const SizedBox(height: 12),
            _InfoRow(
              label: _localized(context, 'Processing Rate', 'پسائی کا ریٹ'),
              value:
                  '${_money(context, item.priceInPaisa)} / '
                  '${_weight(context, item.pricingQuantityGrams)}',
              icon: Icons.price_change_outlined,
            ),
            const Divider(height: 24),
            _InfoRow(
              label: _localized(context, 'Item Charges', 'اس اناج کے چارجز'),
              value: _money(context, item.lineTotalInPaisa),
              icon: Icons.payments_outlined,
              isHighlighted: true,
            ),
          ],
        ),
      ),
    );
  }
}

// SECTION HEADING

class _SectionHeading extends StatelessWidget {
  final String title;
  final String urduTitle;

  const _SectionHeading({required this.title, required this.urduTitle});

  @override
  Widget build(BuildContext context) {
    return Text(
      _localized(context, title, urduTitle),
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
    );
  }
}

// INFORMATION ROW

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final bool isHighlighted;

  const _InfoRow({
    required this.label,
    required this.value,
    required this.icon,
    this.isHighlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 19,
          color: isHighlighted ? AppTheme.primaryGreen : Colors.grey,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: isHighlighted ? AppTheme.darkGreen : Colors.grey,
              fontWeight: isHighlighted ? FontWeight.w600 : FontWeight.normal,
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: isHighlighted ? AppTheme.primaryGreen : null,
              fontSize: isHighlighted ? 16 : 14,
            ),
          ),
        ),
      ],
    );
  }
}

// PROCESSING STATUS CHIP

class _StatusChip extends StatelessWidget {
  final String status;

  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      'Received' => _localized(context, 'Received', 'موصول'),
      'Processing' => _localized(context, 'Processing', 'پسائی جاری'),
      'Ready' => _localized(context, 'Ready', 'تیار'),
      'Delivered' => _localized(context, 'Delivered', 'حوالہ کر دیا گیا'),
      _ => status,
    };

    return Chip(
      avatar: const Icon(Icons.circle, size: 10, color: AppTheme.primaryGreen),
      label: Text(label, style: const TextStyle(fontSize: 12)),
      visualDensity: VisualDensity.compact,
    );
  }
}

// PAYMENT STATUS CHIP

class _PaymentStatusChip extends StatelessWidget {
  final String status;

  const _PaymentStatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      'Unpaid' => _localized(context, 'Unpaid', 'غیر ادا شدہ'),
      'Partially Paid' => _localized(context, 'Partially Paid', 'جزوی ادائیگی'),
      'Paid' => _localized(context, 'Paid', 'ادا شدہ'),
      _ => status,
    };

    final color = switch (status) {
      'Paid' => AppTheme.primaryGreen,
      'Partially Paid' => Colors.orange,
      _ => Colors.red,
    };

    return Chip(
      avatar: Icon(
        status == 'Paid' ? Icons.check_circle : Icons.pending_actions,
        size: 16,
        color: color,
      ),
      label: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: color.withValues(alpha: 0.10),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}

// ERROR VIEW

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(_localized(context, 'Try Again', 'دوبارہ کوشش کریں')),
            ),
          ],
        ),
      ),
    );
  }
}

// DATE FORMATTING

String _formatDateTime(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final year = date.year.toString();
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');

  return '$day/$month/$year  $hour:$minute';
}
