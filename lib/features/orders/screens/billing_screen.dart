import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/localization/app_language.dart';
import '../../printer/services/receipt_print_service.dart';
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

  bool get _isUrdu => ref.read(appLanguageProvider).value == AppLanguage.urdu;

  String _text(String english, String urdu) {
    return _isUrdu ? urdu : english;
  }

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
    final languageState = ref.watch(appLanguageProvider);
    final isUrdu = languageState.value == AppLanguage.urdu;

    String text(String english, String urdu) {
      return isUrdu ? urdu : english;
    }

    final customersAsync = ref.watch(billingCustomersProvider);
    final productsAsync = ref.watch(billingProductsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          text('Grain Intake', 'اناج وصولی'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              text('Customer Details', 'گاہک کی تفصیلات'),
              Icons.person_outline,
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      text('Select Customer', 'گاہک منتخب کریں'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    customersAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, stackTrace) => Text(
                        text(
                          'Unable to load customers. Please try again.',
                          'گاہک لوڈ نہیں ہو سکے۔ براہ کرم دوبارہ کوشش کریں۔',
                        ),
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
                          hint: Text(text('Walk-in Customer', 'عام گاہک')),
                          items: [
                            DropdownMenuItem<int?>(
                              value: null,
                              child: Text(text('Walk-in Customer', 'عام گاہک')),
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
              text('Received Grain', 'وصول شدہ اناج'),
              Icons.scale_outlined,
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      text('Select Grain Type', 'اناج کی قسم منتخب کریں'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    productsAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, stackTrace) => Text(
                        text(
                          'Unable to load grain types. Please try again.',
                          'اناج کی اقسام لوڈ نہیں ہو سکیں۔ براہ کرم دوبارہ کوشش کریں۔',
                        ),
                      ),
                      data: (products) {
                        if (products.isEmpty) {
                          return Text(
                            text(
                              'No active grain types. Add them in Product Management.',
                              'کوئی فعال اناج موجود نہیں۔ پہلے پروڈکٹ مینجمنٹ میں شامل کریں۔',
                            ),
                          );
                        }

                        return DropdownButtonFormField<int>(
                          initialValue: selectedProductId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                          ),
                          hint: Text(text('Choose Grain', 'اناج منتخب کریں')),
                          items: products.map((product) {
                            return DropdownMenuItem<int>(
                              value: product.id,
                              child: Text(
                                '${product.name} — ${_formatMoney(product.priceInPaisa, isUrdu)} / ${(product.pricingQuantityGrams / 1000).toStringAsFixed(2)} ${text('kg', 'کلوگرام')}',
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
                      decoration: InputDecoration(
                        labelText: text(
                          'Received Weight (kg)',
                          'وصول شدہ وزن (کلوگرام)',
                        ),
                        hintText: text('e.g. 25', 'مثلاً 25'),
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.scale_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _addGrain,
                        icon: const Icon(Icons.add),
                        label: Text(text('Add Grain', 'اناج شامل کریں')),
                      ),
                    ),
                    const Divider(height: 28),
                    if (orderItems.isEmpty)
                      Center(
                        child: Text(
                          text(
                            'No grain added yet',
                            'ابھی کوئی اناج شامل نہیں کیا گیا',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.grey),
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
                            '${item.quantityKg.toStringAsFixed(2)} ${text('kg', 'کلوگرام')} × ${_formatMoney(item.product.priceInPaisa, isUrdu)} / ${(item.product.pricingQuantityGrams / 1000).toStringAsFixed(2)} ${text('kg', 'کلوگرام')}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _formatMoney(item.lineTotalInPaisa, isUrdu),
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
                                tooltip: text('Remove', 'ہٹائیں'),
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
            _sectionTitle(text('Charges', 'چارجز'), Icons.receipt_outlined),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _SummaryRow(
                      title: text('Processing Charges', 'پسائی کے چارجز'),
                      value: _formatMoney(subtotalInPaisa, isUrdu),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: additionalChargesController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: text(
                          'Additional Charges (Rs.)',
                          'اضافی چارجز (روپے)',
                        ),
                        border: const OutlineInputBorder(),
                        prefixText: isUrdu ? 'روپے ' : 'Rs. ',
                      ),
                    ),
                    const Divider(height: 28),
                    _SummaryRow(
                      title: text('Grand Total', 'کل رقم'),
                      value: _formatMoney(grandTotalInPaisa, isUrdu),
                      isTotal: true,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              text(
                'Note: Processing charges are calculated from the grain weight received, not the flour weight returned.',
                'نوٹ: پسائی کے چارجز وصول شدہ اناج کے وزن کے مطابق ہوں گے، واپس کیے گئے آٹے کے وزن کے مطابق نہیں۔',
              ),
              style: const TextStyle(fontSize: 12, color: Colors.grey),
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
                      ? text('Saving...', 'محفوظ ہو رہا ہے...')
                      : text('Save Intake', 'وصولی محفوظ کریں'),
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
      _showMessage(_text('Please select grain', 'براہ کرم اناج منتخب کریں'));
      return;
    }

    if (quantity == null ||
        !quantity.isFinite ||
        quantity <= 0 ||
        quantity > 1000000) {
      _showMessage(_text('Enter a valid weight', 'درست وزن درج کریں'));
      return;
    }

    if ((quantity * 1000).round() <= 0) {
      _showMessage(_text('Weight is too small', 'وزن بہت کم ہے'));
      return;
    }

    final products = ref.read(billingProductsProvider).asData?.value;

    if (products == null) {
      _showMessage(
        _text('Grain types are still loading', 'اناج لوڈ ہو رہا ہے'),
      );
      return;
    }

    final matchingProducts = products.where(
      (product) => product.id == productId,
    );

    if (matchingProducts.isEmpty) {
      _showMessage(
        _text('Grain is no longer available', 'اناج اب دستیاب نہیں ہے'),
      );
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
      _showMessage(_text('Add grain first', 'پہلے اناج شامل کریں'));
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
        _text('Enter valid additional charges', 'درست اضافی چارجز درج کریں'),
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

      // The order is already safely saved. Printing is a separate operation.
      var printFailed = false;

      try {
        await ReceiptPrintService.instance.printOrderReceipt(
          database: database,
          orderId: orderId,
          isUrdu: _isUrdu,
          automatic: true,
        );
      } catch (_) {
        printFailed = true;
      }

      if (!mounted) return;

      final message = printFailed
          ? _text(
              'Order saved, but receipt printing failed. You can reprint it from Order Details.',
              'آرڈر محفوظ ہو گیا، لیکن رسید پرنٹ نہیں ہو سکی۔ آپ آرڈر کی تفصیلات سے دوبارہ پرنٹ کر سکتے ہیں۔',
            )
          : _text(
              'Order saved successfully. ID: $orderId',
              'آرڈر کامیابی سے محفوظ ہو گیا۔ شناختی نمبر: $orderId',
            );

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;

      _showMessage(
        _text(
          'Unable to save order. Please try again.',
          'آرڈر محفوظ نہیں ہو سکا۔ براہ کرم دوبارہ کوشش کریں۔',
        ),
      );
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

  Widget _sectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF245C43)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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

String _formatMoney(int paisa, bool isUrdu) {
  final amount = (paisa / 100).toStringAsFixed(2);
  return isUrdu ? 'روپے $amount' : 'Rs. $amount';
}
