import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../models/order_item_input.dart';

final billingProductsProvider = FutureProvider.autoDispose<List<Product>>((
  ref,
) async {
  final database = ref.watch(appDatabaseProvider);
  return database.getActiveProducts();
});

final billingCustomersProvider = FutureProvider.autoDispose<List<Customer>>((
  ref,
) async {
  final database = ref.watch(appDatabaseProvider);
  return database.getAllCustomers();
});

class _BillingItem {
  final Product product;
  final double quantityKg;

  const _BillingItem({required this.product, required this.quantityKg});

  int get quantityGrams => (quantityKg * 1000).round();

  int get lineTotalInPaisa {
    return (product.priceInPaisa * quantityGrams / product.pricingQuantityGrams)
        .round();
  }
}

class BillingScreen extends ConsumerStatefulWidget {
  const BillingScreen({super.key});

  @override
  ConsumerState<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends ConsumerState<BillingScreen> {
  int? selectedCustomerId;
  int? selectedProductId;

  final TextEditingController quantityController = TextEditingController();
  final TextEditingController additionalChargesController =
      TextEditingController(text: '0');

  final List<_BillingItem> orderItems = [];

  bool isSaving = false;

  int get subtotalInPaisa {
    return orderItems.fold(0, (total, item) => total + item.lineTotalInPaisa);
  }

  int get additionalChargesInPaisa {
    final rupees =
        double.tryParse(additionalChargesController.text.trim()) ?? 0;

    if (!rupees.isFinite || rupees < 0) return 0;

    return (rupees * 100).round();
  }

  int get grandTotalInPaisa {
    return subtotalInPaisa + additionalChargesInPaisa;
  }

  @override
  void dispose() {
    quantityController.dispose();
    additionalChargesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(billingCustomersProvider);
    final productsAsync = ref.watch(billingProductsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Grain Intake', style: TextStyle(fontWeight: FontWeight.bold)),
            Text('اناج وصولی', style: TextStyle(fontSize: 12)),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              'Customer Details',
              'گاہک کی تفصیلات',
              Icons.person_outline,
            ),
            const SizedBox(height: 12),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Select Customer / گاہک منتخب کریں',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),

                    customersAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, stackTrace) => const Text(
                        'Unable to load customers / گاہک لوڈ نہیں ہو سکے',
                      ),
                      data: (customers) {
                        return DropdownButtonFormField<int?>(
                          initialValue: selectedCustomerId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 14,
                            ),
                          ),
                          hint: const Text('Walk-in Customer / عام گاہک'),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('Walk-in Customer / عام گاہک'),
                            ),
                            ...customers.map(
                              (customer) => DropdownMenuItem<int?>(
                                value: customer.id,
                                child: Text(customer.name),
                              ),
                            ),
                          ],
                          onChanged: (value) {
                            setState(() {
                              selectedCustomerId = value;
                            });
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            _sectionTitle(
              'Received Grain',
              'وصول شدہ اناج',
              Icons.scale_outlined,
            ),
            const SizedBox(height: 12),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Select Grain Type / اناج کی قسم منتخب کریں',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),

                    productsAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, stackTrace) => const Text(
                        'Unable to load grain types / اناج کی اقسام لوڈ نہیں ہو سکیں',
                      ),
                      data: (products) {
                        if (products.isEmpty) {
                          return const Text(
                            'No active grain types. Add them in Product Management. / کوئی فعال اناج موجود نہیں۔ پہلے پروڈکٹ مینجمنٹ میں شامل کریں۔',
                          );
                        }

                        return DropdownButtonFormField<int>(
                          initialValue: selectedProductId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                          ),
                          hint: const Text('Choose Grain / اناج منتخب کریں'),
                          items: products.map((product) {
                            return DropdownMenuItem<int>(
                              value: product.id,
                              child: Text(
                                '${product.name} — ${_formatMoney(product.priceInPaisa)} / ${(product.pricingQuantityGrams / 1000).toStringAsFixed(2)} kg',
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              selectedProductId = value;
                            });
                          },
                        );
                      },
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: quantityController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Received Weight (kg) / وصول شدہ وزن',
                        hintText: 'e.g. 25',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.scale_outlined),
                      ),
                    ),

                    const SizedBox(height: 12),

                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _addGrain,
                        icon: const Icon(Icons.add),
                        label: const Text('Add Grain / اناج شامل کریں'),
                      ),
                    ),

                    const Divider(height: 28),

                    if (orderItems.isEmpty)
                      const Center(
                        child: Text(
                          'No grain added yet / ابھی کوئی اناج شامل نہیں کیا گیا',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                    else
                      ...orderItems.asMap().entries.map((entry) {
                        final index = entry.key;
                        final item = entry.value;

                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(item.product.name),
                          subtitle: Text(
                            '${item.quantityKg.toStringAsFixed(2)} kg × ${_formatMoney(item.product.priceInPaisa)} / ${(item.product.pricingQuantityGrams / 1000).toStringAsFixed(2)} kg',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _formatMoney(item.lineTotalInPaisa),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  setState(() {
                                    orderItems.removeAt(index);
                                  });
                                },
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.red,
                                ),
                                tooltip: 'Remove / ہٹائیں',
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            _sectionTitle('Charges', 'چارجز', Icons.receipt_outlined),
            const SizedBox(height: 12),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _SummaryRow(
                      title: 'Processing Charges / پسائی کے چارجز',
                      value: _formatMoney(subtotalInPaisa),
                    ),

                    const SizedBox(height: 16),

                    TextField(
                      controller: additionalChargesController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Additional Charges (Rs.) / اضافی چارجز',
                        border: OutlineInputBorder(),
                        prefixText: 'Rs. ',
                      ),
                    ),

                    const Divider(height: 28),

                    _SummaryRow(
                      title: 'Grand Total / کل رقم',
                      value: _formatMoney(grandTotalInPaisa),
                      isTotal: true,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            const Text(
              'Note: Processing charges are calculated from the grain weight received, not the flour weight returned. / نوٹ: پسائی کے چارجز وصول شدہ اناج کے وزن کے مطابق ہوں گے، واپس کیے گئے آٹے کے وزن کے مطابق نہیں۔',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),

            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton.icon(
                onPressed: isSaving || orderItems.isEmpty ? null : _saveOrder,
                icon: isSaving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(
                  isSaving
                      ? 'Saving... / محفوظ ہو رہا ہے'
                      : 'Save Intake / وصولی محفوظ کریں',
                ),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _addGrain() {
    final productId = selectedProductId;
    final quantity = double.tryParse(quantityController.text.trim());

    if (productId == null) {
      _showMessage('Please select grain / اناج منتخب کریں');
      return;
    }

    if (quantity == null ||
        !quantity.isFinite ||
        quantity <= 0 ||
        quantity > 1000000) {
      _showMessage('Enter a valid weight / درست وزن درج کریں');
      return;
    }

    if ((quantity * 1000).round() <= 0) {
      _showMessage('Weight is too small / وزن بہت کم ہے');
      return;
    }

    final products = ref.read(billingProductsProvider).asData?.value;

    if (products == null) {
      _showMessage('Grain types are still loading / اناج لوڈ ہو رہا ہے');
      return;
    }

    final matchingProducts = products.where(
      (product) => product.id == productId,
    );

    if (matchingProducts.isEmpty) {
      _showMessage('Grain is no longer available / اناج دستیاب نہیں');
      return;
    }

    final product = matchingProducts.first;

    setState(() {
      orderItems.add(_BillingItem(product: product, quantityKg: quantity));

      quantityController.clear();
      selectedProductId = null;
    });
  }

  Future<void> _saveOrder() async {
    if (orderItems.isEmpty) {
      _showMessage('Add grain first / پہلے اناج شامل کریں');
      return;
    }

    final additionalCharges = double.tryParse(
      additionalChargesController.text.trim(),
    );

    if (additionalCharges == null ||
        !additionalCharges.isFinite ||
        additionalCharges < 0 ||
        additionalCharges > 100000000) {
      _showMessage(
        'Enter valid additional charges / درست اضافی چارجز درج کریں',
      );
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      final database = ref.read(appDatabaseProvider);

      final orderId = await database.createOrder(
        customerId: selectedCustomerId,
        items: orderItems.map((item) {
          return OrderItemInput(
            productId: item.product.id,
            quantityGrams: item.quantityGrams,
          );
        }).toList(),
        additionalChargesInPaisa: (additionalCharges * 100).round(),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Order saved successfully / آرڈر کامیابی سے محفوظ ہو گیا۔ ID: $orderId',
          ),
        ),
      );

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      _showMessage('Unable to save order / آرڈر محفوظ نہیں ہو سکا: $error');
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _sectionTitle(String title, String urduTitle, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF245C43)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                urduTitle,
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String title;
  final String value;
  final bool isTotal;

  const _SummaryRow({
    required this.title,
    required this.value,
    this.isTotal = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
              fontSize: isTotal ? 16 : 14,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: isTotal ? 19 : 14,
            color: isTotal ? const Color(0xFF245C43) : Colors.black87,
          ),
        ),
      ],
    );
  }
}

String _formatMoney(int paisa) {
  return 'Rs. ${(paisa / 100).toStringAsFixed(2)}';
}
