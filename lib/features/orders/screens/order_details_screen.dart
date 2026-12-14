import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/theme/app_theme.dart';
import 'edit_order_screen.dart';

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
    final orderAsync = ref.watch(orderDetailsProvider(orderId));
    final itemsAsync = ref.watch(orderItemsDetailsProvider(orderId));
    final paymentsAsync = ref.watch(orderPaymentsProvider(orderId));
    final paymentSummaryAsync = ref.watch(orderPaymentSummaryProvider(orderId));

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Order Details',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text('آرڈر کی تفصیلات', style: TextStyle(fontSize: 12)),
          ],
        ),
      ),
      body: orderAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => _ErrorView(
          message: 'Unable to load order / آرڈر لوڈ نہیں ہو سکا',
          onRetry: () => ref.invalidate(orderDetailsProvider(orderId)),
        ),
        data: (order) {
          if (order == null) {
            return const Center(
              child: Text(
                'Order not found / آرڈر نہیں ملا',
                textAlign: TextAlign.center,
              ),
            );
          }

          return itemsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => _ErrorView(
              message: 'Unable to load grain items / اجناس لوڈ نہیں ہو سکیں',
              onRetry: () => ref.invalidate(orderItemsDetailsProvider(orderId)),
            ),
            data: (items) {
              return paymentsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => _ErrorView(
                  message:
                      'Unable to load payments / ادائیگیاں لوڈ نہیں ہو سکیں',
                  onRetry: () => ref.invalidate(orderPaymentsProvider(orderId)),
                ),
                data: (payments) {
                  return paymentSummaryAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (error, stackTrace) => _ErrorView(
                      message: 'Unable to calculate payment summary / ادائیگی کا حساب نہیں ہو سکا',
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
                              title: const Text('Delete Order / آرڈر حذف کریں'),
                              content: Text(
                                'Are you sure you want to delete '
                                '${order.invoiceNumber}?\n\n'
                                'This action cannot be undone.\n'
                                'کیا آپ واقعی یہ آرڈر حذف کرنا چاہتے ہیں؟',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () {
                                    Navigator.pop(dialogContext, false);
                                  },
                                  child: const Text('Cancel / منسوخ'),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.red,
                                  ),
                                  onPressed: () {
                                    Navigator.pop(dialogContext, true);
                                  },
                                  child: const Text('Delete / حذف کریں'),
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
                              const SnackBar(
                                content: Text(
                                  'Order deleted / آرڈر حذف کر دیا گیا',
                                ),
                              ),
                            );

                            Navigator.pop(context, true);
                          } catch (error) {
                            if (!context.mounted) return;

                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Unable to delete order. '
                                  'Orders with payment records cannot be deleted.\n'
                                  '$error',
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
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _OrderDetailsContent({
    required this.order,
    required this.items,
    required this.payments,
    required this.paymentSummary,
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
          // INVOICE HEADER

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

                  // PROCESSING CONTROLS
                  _ProcessingControls(order: order),

                  const Divider(height: 24),
                  _InfoRow(
                    label: 'Order Date / تاریخ',
                    value: _formatDateTime(order.createdAt),
                    icon: Icons.calendar_today_outlined,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // EDIT AND DELETE ACTIONS
          Row(
            children: [
              if (!isDelivered)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit / ترمیم'),
                  ),
                ),
              if (!isDelivered) const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete / حذف'),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                ),
              ),
            ],
          ),

          if (isDelivered) ...[
            const SizedBox(height: 8),
            const Text(
              'Delivered orders cannot be edited. '
              'حوالہ شدہ آرڈر میں ترمیم نہیں ہو سکتی۔',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],

          const SizedBox(height: 20),

          // CUSTOMER INFORMATION
          const _SectionHeading(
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
                    label: 'Customer / گاہک',
                    value: order.customerName ?? 'Walk-in Customer / عام گاہک',
                    icon: Icons.person_outline,
                  ),
                  if (order.customerPhone != null &&
                      order.customerPhone!.isNotEmpty) ...[
                    const Divider(height: 22),
                    _InfoRow(
                      label: 'Phone / فون',
                      value: order.customerPhone!,
                      icon: Icons.phone_outlined,
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // GRAIN INTAKE
          _SectionHeading(
            title: 'Grain Intake (${items.length})',
            urduTitle: 'موصول شدہ اناج',
          ),
          const SizedBox(height: 10),

          if (items.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No grain items found / کوئی اناج موجود نہیں'),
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
                label: 'Total Grain Received / کل موصول شدہ وزن',
                value: _formatWeight(totalGrainWeight),
                icon: Icons.scale_outlined,
                isHighlighted: true,
              ),
            ),
          ),

          const SizedBox(height: 20),

          // CHARGES SUMMARY
          const _SectionHeading(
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
                    label: 'Grain Processing Charges / پسائی',
                    value: _formatMoney(
                      items.fold<int>(
                        0,
                        (total, item) => total + item.lineTotalInPaisa,
                      ),
                    ),
                    icon: Icons.grain,
                  ),
                  const Divider(height: 22),
                  _InfoRow(
                    label: 'Additional Charges / اضافی چارجز',
                    value: _formatMoney(order.additionalChargesInPaisa),
                    icon: Icons.add_circle_outline,
                  ),
                  const Divider(height: 22),
                  _InfoRow(
                    label: 'Total Charges / کل چارجز',
                    value: _formatMoney(order.totalInPaisa),
                    icon: Icons.account_balance_wallet_outlined,
                    isHighlighted: true,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // PAYMENT SUMMARY
          const _SectionHeading(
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
                      const Expanded(
                        child: Text(
                          'Payment Status / ادائیگی کی صورتحال',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      _PaymentStatusChip(status: paymentSummary.paymentStatus),
                    ],
                  ),
                  const Divider(height: 24),
                  _InfoRow(
                    label: 'Total Charges / کل رقم',
                    value: _formatMoney(order.totalInPaisa),
                    icon: Icons.receipt_outlined,
                  ),
                  const Divider(height: 22),
                  _InfoRow(
                    label: 'Total Paid / کل ادا شدہ',
                    value: _formatMoney(paymentSummary.totalPaidInPaisa),
                    icon: Icons.check_circle_outline,
                  ),
                  const Divider(height: 22),
                  _InfoRow(
                    label: 'Outstanding Balance / بقایا رقم',
                    value: _formatMoney(paymentSummary.outstandingInPaisa),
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
                        label: const Text('Add Payment / ادائیگی درج کریں'),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 12),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.verified,
                          color: AppTheme.primaryGreen,
                          size: 18,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Fully Paid / مکمل ادائیگی ہو چکی ہے',
                          style: TextStyle(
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

          // PAYMENT HISTORY
          _SectionHeading(
            title: 'Payment History (${payments.length})',
            urduTitle: 'ادائیگیوں کی تفصیل',
          ),
          const SizedBox(height: 10),

          if (payments.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.history, color: Colors.grey),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'No payments recorded yet.\n'
                        'ابھی تک کوئی ادائیگی درج نہیں ہوئی۔',
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...payments.asMap().entries.map((entry) {
              return _PaymentHistoryCard(
                payment: entry.value,
                index: entry.key + 1,
              );
            }),

          // DELIVERY INFORMATION
          if (order.deliveredAt != null) ...[
            const SizedBox(height: 20),
            const _SectionHeading(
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
                      label: 'Flour Returned / واپس کیا گیا آٹا',
                      value: order.deliveredFlourWeightGrams == null
                          ? 'Not recorded'
                          : _formatWeight(order.deliveredFlourWeightGrams!),
                      icon: Icons.inventory_2_outlined,
                    ),
                    const Divider(height: 22),
                    _InfoRow(
                      label: 'Delivery Date / حوالگی کی تاریخ',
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
              'ChakkiFlow | چکی فلو',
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
        const Text(
          'Processing Status / کام کی صورتحال',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),

        DropdownButtonFormField<String>(
          initialValue: order.processingStatus,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          items: const [
            DropdownMenuItem(
              value: 'Received',
              child: Text('Received / موصول'),
            ),
            DropdownMenuItem(
              value: 'Processing',
              child: Text('Processing / پسائی جاری'),
            ),
            DropdownMenuItem(value: 'Ready', child: Text('Ready / تیار')),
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

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Status updated to $newStatus / صورتحال تبدیل ہو گئی',
                  ),
                ),
              );
            } catch (error) {
              if (!context.mounted) return;

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Unable to update status / صورتحال تبدیل نہیں ہو سکی\n'
                    '$error',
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
              label: const Text('Mark as Delivered / حوالہ کر دیا'),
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
              title: const Text('Complete Delivery\nحوالگی مکمل کریں'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Invoice: ${order.invoiceNumber}'),
                  const SizedBox(height: 14),
                  const Text(
                    'Enter the actual weight of flour returned to the customer.',
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'گاہک کو واپس کیے گئے آٹے کا اصل وزن درج کریں۔',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: weightController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Flour Returned (kg) / آٹے کا وزن',
                      hintText: 'e.g. 24.50',
                      suffixText: 'kg',
                      border: OutlineInputBorder(),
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
                  child: const Text('Cancel / منسوخ'),
                ),
                FilledButton(
                  onPressed: () {
                    final weight = double.tryParse(
                      weightController.text.trim(),
                    );

                    if (weight == null || !weight.isFinite || weight <= 0) {
                      setDialogState(() {
                        validationError =
                            'Enter a valid weight greater than zero.';
                      });
                      return;
                    }

                    Navigator.pop(dialogContext, weight);
                  },
                  child: const Text('Confirm Delivery / تصدیق کریں'),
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
      const SnackBar(
        content: Text('Delivery completed successfully / حوالگی مکمل ہو گئی'),
      ),
    );
  } catch (error) {
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Unable to complete delivery / حوالگی مکمل نہیں ہو سکی\n'
          '$error',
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
              title: const Text('Add Payment\nادائیگی درج کریں'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Invoice: ${order.invoiceNumber}'),
                    const SizedBox(height: 8),
                    Text('Order Total: ${_formatMoney(order.totalInPaisa)}'),
                    const SizedBox(height: 18),
                    TextField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Payment Amount (Rs.) / رقم',
                        hintText: 'e.g. 1000',
                        border: OutlineInputBorder(),
                        prefixText: 'Rs. ',
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: noteController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Note (Optional) / تفصیل',
                        hintText: 'e.g. First installment',
                        border: OutlineInputBorder(),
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
                  child: const Text('Cancel / منسوخ'),
                ),
                FilledButton(
                  onPressed: () {
                    final amount = double.tryParse(
                      amountController.text.trim(),
                    );

                    if (amount == null || !amount.isFinite || amount <= 0) {
                      setDialogState(() {
                        validationError =
                            'Enter a valid payment amount greater than zero.';
                      });
                      return;
                    }

                    Navigator.pop(dialogContext, true);
                  },
                  child: const Text('Save Payment / محفوظ کریں'),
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

    await database.addPayment(
      orderId: order.id,
      amountInPaisa: amountInPaisa,
      note: noteController.text.trim().isEmpty
          ? null
          : noteController.text.trim(),
    );

    ref.invalidate(orderPaymentsProvider(order.id));
    ref.invalidate(orderPaymentSummaryProvider(order.id));

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Payment saved successfully / ادائیگی محفوظ ہو گئی'),
      ),
    );
  } catch (error) {
    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Unable to save payment / ادائیگی محفوظ نہیں ہو سکی\n'
          '$error',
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

  const _PaymentHistoryCard({required this.payment, required this.index});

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
                const Expanded(
                  child: Text(
                    'Payment Received / ادائیگی موصول',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  _formatMoney(payment.amountInPaisa),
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
              label: 'Payment Date / تاریخ ادائیگی',
              value: _formatDateTime(payment.paidAt),
              icon: Icons.calendar_today_outlined,
            ),
            if (payment.note != null && payment.note!.isNotEmpty) ...[
              const SizedBox(height: 12),
              _InfoRow(
                label: 'Note / تفصیل',
                value: payment.note!,
                icon: Icons.notes_outlined,
              ),
            ],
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
    final pricingQuantityKg = item.pricingQuantityGrams / 1000;
    final receivedWeightKg = item.quantityGrams / 1000;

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
              label: 'Grain Received / موصول شدہ اناج',
              value: '${receivedWeightKg.toStringAsFixed(2)} kg',
              icon: Icons.scale_outlined,
            ),
            const SizedBox(height: 12),
            _InfoRow(
              label: 'Processing Rate / پسائی کا ریٹ',
              value:
                  '${_formatMoney(item.priceInPaisa)} / '
                  '${pricingQuantityKg.toStringAsFixed(2)} kg',
              icon: Icons.price_change_outlined,
            ),
            const Divider(height: 24),
            _InfoRow(
              label: 'Item Charges / اس اناج کے چارجز',
              value: _formatMoney(item.lineTotalInPaisa),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(
          urduTitle,
          style: const TextStyle(color: Colors.grey, fontSize: 13),
        ),
      ],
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
      'Received' => 'Received / موصول',
      'Processing' => 'Processing / پسائی جاری',
      'Ready' => 'Ready / تیار',
      'Delivered' => 'Delivered / حوالے کر دیا',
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
      'Unpaid' => 'Unpaid / بقایا',
      'Partially Paid' => 'Partially Paid / جزوی ادائیگی',
      'Paid' => 'Paid / ادا شدہ',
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
              label: const Text('Try Again / دوبارہ کوشش کریں'),
            ),
          ],
        ),
      ),
    );
  }
}

// FORMATTING HELPERS

String _formatMoney(int paisa) {
  return 'Rs. ${(paisa / 100).toStringAsFixed(2)}';
}

String _formatWeight(int grams) {
  return '${(grams / 1000).toStringAsFixed(2)} kg';
}

String _formatDateTime(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final year = date.year.toString();
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');

  return '$day/$month/$year  $hour:$minute';
}
