import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';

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
    final numerator = product.priceInPaisa * quantityGrams;

    return (numerator / product.pricingQuantityGrams).round();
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

  final List<_BillingItem> orderItems = [];

  @override
  void dispose() {
    quantityController.dispose();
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
            Text('New Order', style: TextStyle(fontWeight: FontWeight.bold)),
            Text('نیا آرڈر', style: TextStyle(fontSize: 12)),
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
                      error: (error, stackTrace) => Text(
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
              'Order Items',
              'آرڈر کی اشیاء',
              Icons.shopping_basket_outlined,
            ),
            const SizedBox(height: 12),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Select Product / پروڈکٹ منتخب کریں',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),

                    productsAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, stackTrace) => const Text(
                        'Unable to load products / پروڈکٹس لوڈ نہیں ہو سکیں',
                      ),
                      data: (products) {
                        if (products.isEmpty) {
                          return const Text(
                            'No active products available. Add products first. / کوئی فعال پروڈکٹ موجود نہیں۔ پہلے پروڈکٹس شامل کریں۔',
                          );
                        }

                        return DropdownButtonFormField<int>(
                          initialValue: selectedProductId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                          ),
                          hint: const Text(
                            'Choose Product / پروڈکٹ منتخب کریں',
                          ),
                          items: products.map((product) {
                            return DropdownMenuItem<int>(
                              value: product.id,
                              child: Text(
                                '${product.name} — Rs. ${(product.priceInPaisa / 100).toStringAsFixed(2)}',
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
                        labelText: 'Quantity (kg) / مقدار (کلوگرام)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.scale_outlined),
                      ),
                    ),

                    const SizedBox(height: 12),

                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _addProductToOrder,
                        icon: const Icon(Icons.add),
                        label: const Text('Add Product / پروڈکٹ شامل کریں'),
                      ),
                    ),

                    const Divider(height: 28),

                    if (orderItems.isEmpty)
                      const Center(
                        child: Text(
                          'No products added yet / ابھی کوئی پروڈکٹ شامل نہیں',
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
                            '${item.quantityKg} kg × Rs. ${(item.product.priceInPaisa / 100).toStringAsFixed(2)} / ${(item.product.pricingQuantityGrams / 1000).toStringAsFixed(2)} kg',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Rs. ${(item.lineTotalInPaisa / 100).toStringAsFixed(2)}',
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

            _sectionTitle(
              'Order Summary',
              'آرڈر کا خلاصہ',
              Icons.receipt_outlined,
            ),
            const SizedBox(height: 12),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: const [
                    _SummaryRow(
                      title: 'Subtotal / ذیلی رقم',
                      value: 'Rs. 0.00',
                    ),
                    SizedBox(height: 12),
                    _SummaryRow(
                      title: 'Additional Charges / اضافی چارجز',
                      value: 'Rs. 0.00',
                    ),
                    Divider(height: 24),
                    _SummaryRow(
                      title: 'Grand Total / کل رقم',
                      value: 'Rs. 0.00',
                      isTotal: true,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton.icon(
                onPressed: null,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Save Order / آرڈر محفوظ کریں'),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _addProductToOrder() {
    final productId = selectedProductId;
    final quantity = double.tryParse(quantityController.text.trim());

    if (productId == null) {
      _showMessage('Please select a product / پروڈکٹ منتخب کریں');
      return;
    }

    if (quantity == null || !quantity.isFinite || quantity <= 0) {
      _showMessage('Enter a valid quantity / درست مقدار درج کریں');
      return;
    }

    final products = ref.read(billingProductsProvider).asData?.value;

    if (products == null) {
      _showMessage('Products are still loading / پروڈکٹس لوڈ ہو رہی ہیں');
      return;
    }

    final matchingProducts = products.where(
      (product) => product.id == productId,
    );

    if (matchingProducts.isEmpty) {
      _showMessage('Product is no longer available / پروڈکٹ دستیاب نہیں');
      return;
    }

    setState(() {
      orderItems.add(
        _BillingItem(product: matchingProducts.first, quantityKg: quantity),
      );

      quantityController.clear();
      selectedProductId = null;
    });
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
