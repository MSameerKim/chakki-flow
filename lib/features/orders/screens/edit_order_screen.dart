import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../models/order_item_input.dart';

// EDIT ORDER DATA

class EditOrderData {
  final Order order;
  final List<OrderItem> items;
  final List<Product> products;
  final List<Customer> customers;

  const EditOrderData({
    required this.order,
    required this.items,
    required this.products,
    required this.customers,
  });
}

final editOrderDataProvider = FutureProvider.autoDispose
    .family<EditOrderData, int>((ref, orderId) async {
      final database = ref.watch(appDatabaseProvider);

      final order = await database.getOrderById(orderId);

      if (order == null) {
        throw StateError('Order does not exist.');
      }

      final items = await database.getOrderItems(orderId);
      final products = await database.getAllProducts();
      final customers = await database.getAllCustomers();

      return EditOrderData(
        order: order,
        items: items,
        products: products,
        customers: customers,
      );
    });

// EDIT ITEM DRAFT

class _EditItemDraft {
  int? productId;
  final TextEditingController quantityController;

  _EditItemDraft({required this.productId, required String quantityKg})
    : quantityController = TextEditingController(text: quantityKg);

  void dispose() {
    quantityController.dispose();
  }
}

// EDIT ORDER SCREEN

class EditOrderScreen extends ConsumerStatefulWidget {
  final int orderId;

  const EditOrderScreen({super.key, required this.orderId});

  @override
  ConsumerState<EditOrderScreen> createState() => _EditOrderScreenState();
}

class _EditOrderScreenState extends ConsumerState<EditOrderScreen> {
  int? selectedCustomerId;
  int? selectedProductId;

  final TextEditingController newQuantityController = TextEditingController();

  final TextEditingController additionalChargesController =
      TextEditingController();

  final List<_EditItemDraft> orderItems = [];

  bool isInitialized = false;
  bool isSaving = false;

  @override
  void dispose() {
    newQuantityController.dispose();
    additionalChargesController.dispose();

    for (final item in orderItems) {
      item.dispose();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dataAsync = ref.watch(editOrderDataProvider(widget.orderId));

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Edit Order', style: TextStyle(fontWeight: FontWeight.bold)),
            Text('آرڈر میں ترمیم', style: TextStyle(fontSize: 12)),
          ],
        ),
      ),
      body: dataAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => _errorView(error.toString()),
        data: (data) {
          if (!isInitialized) {
            _initialize(data);
          }

          if (data.order.deliveredAt != null ||
              data.order.processingStatus == 'Delivered') {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Delivered orders cannot be edited. / حوالے کیے گئے آرڈر میں ترمیم نہیں ہو سکتی۔',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return _buildForm(data);
        },
      ),
    );
  }

  void _initialize(EditOrderData data) {
    selectedCustomerId = data.order.customerId;

    additionalChargesController.text =
        (data.order.additionalChargesInPaisa / 100).toStringAsFixed(2);

    for (final item in data.items) {
      orderItems.add(
        _EditItemDraft(
          productId: item.productId,
          quantityKg: (item.quantityGrams / 1000).toStringAsFixed(2),
        ),
      );
    }

    isInitialized = true;
  }

  Widget _buildForm(EditOrderData data) {
    final subtotal = _calculateSubtotal(data.products);

    final additionalCharges =
        double.tryParse(additionalChargesController.text.trim()) ?? 0;

    final validAdditionalCharges =
        additionalCharges.isFinite && additionalCharges >= 0
        ? (additionalCharges * 100).round()
        : 0;

    final grandTotal = subtotal + validAdditionalCharges;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Invoice / انوائس',
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    data.order.invoiceNumber,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Original invoice number and order date will remain unchanged. / اصل انوائس نمبر اور تاریخ تبدیل نہیں ہوں گے۔',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          _sectionTitle(
            'Customer Details',
            'گاہک کی تفصیلات',
            Icons.person_outline,
          ),
          const SizedBox(height: 10),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: DropdownButtonFormField<int?>(
                initialValue: selectedCustomerId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Customer / گاہک',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Walk-in Customer / عام گاہک'),
                  ),
                  ...data.customers.map(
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
              ),
            ),
          ),

          const SizedBox(height: 20),

          _sectionTitle('Grain Items', 'اناج کی تفصیلات', Icons.scale_outlined),
          const SizedBox(height: 10),

          ...orderItems.asMap().entries.map((entry) {
            final index = entry.key;
            final item = entry.value;

            return Card(
              key: ObjectKey(item),
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Grain ${index + 1} / اناج ${index + 1}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove / ہٹائیں',
                          onPressed: () {
                            setState(() {
                              final removed = orderItems.removeAt(index);
                              removed.dispose();
                            });
                          },
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int?>(
                      initialValue: item.productId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Grain Type / اناج کی قسم',
                        border: OutlineInputBorder(),
                      ),
                      hint: const Text('Select grain / اناج منتخب کریں'),
                      items: data.products.map((product) {
                        return DropdownMenuItem<int?>(
                          value: product.id,
                          child: Text(
                            '${product.name} — ${product.isActive ? "Active" : "Inactive"}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          item.productId = value;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: item.quantityController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Received Weight (kg) / موصول شدہ وزن',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.scale_outlined),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 8),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Add Another Grain / مزید اناج شامل کریں',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: selectedProductId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Grain Type / اناج کی قسم',
                      border: OutlineInputBorder(),
                    ),
                    hint: const Text('Select grain / اناج منتخب کریں'),
                    items: data.products
                        .where((product) => product.isActive)
                        .map(
                          (product) => DropdownMenuItem<int>(
                            value: product.id,
                            child: Text(product.name),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      setState(() {
                        selectedProductId = value;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: newQuantityController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Received Weight (kg) / وزن',
                      hintText: 'e.g. 25',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _addGrain(data.products),
                      icon: const Icon(Icons.add),
                      label: const Text('Add Grain / اناج شامل کریں'),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          _sectionTitle('Charges', 'چارجز', Icons.receipt_outlined),
          const SizedBox(height: 10),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _summaryRow(
                    'Processing Charges / پسائی کے چارجز',
                    _formatMoney(subtotal),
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
                  _summaryRow(
                    'New Total / نئی کل رقم',
                    _formatMoney(grandTotal),
                    isTotal: true,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          const Text(
            'Existing product rates are preserved when the same grain is retained. Newly added grains use their current product rates. / موجودہ اناج کا پرانا ریٹ برقرار رہے گا، جبکہ نئے اناج پر موجودہ ریٹ لاگو ہوگا۔',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),

          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton.icon(
              onPressed: isSaving ? null : () => _saveOrder(data),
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
                    : 'Save Changes / تبدیلیاں محفوظ کریں',
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  void _addGrain(List<Product> products) {
    final productId = selectedProductId;
    final quantity = double.tryParse(newQuantityController.text.trim());

    if (productId == null) {
      _showMessage('Please select grain / اناج منتخب کریں');
      return;
    }

    if (quantity == null ||
        !quantity.isFinite ||
        quantity <= 0 ||
        quantity > 1000000 ||
        (quantity * 1000).round() <= 0) {
      _showMessage('Enter a valid weight / درست وزن درج کریں');
      return;
    }

    setState(() {
      orderItems.add(
        _EditItemDraft(productId: productId, quantityKg: quantity.toString()),
      );

      selectedProductId = null;
      newQuantityController.clear();
    });
  }

  int _calculateSubtotal(List<Product> products) {
    var subtotal = 0;

    for (final item in orderItems) {
      final productId = item.productId;
      final quantity = double.tryParse(item.quantityController.text.trim());

      if (productId == null ||
          quantity == null ||
          !quantity.isFinite ||
          quantity <= 0) {
        continue;
      }

      final matchingProducts = products.where(
        (product) => product.id == productId,
      );

      if (matchingProducts.isEmpty) continue;

      final product = matchingProducts.first;
      final quantityGrams = (quantity * 1000).round();

      // This is a preview only. The database preserves historical rates
      // for existing products when the order is saved.
      final lineTotal =
          (product.priceInPaisa * quantityGrams / product.pricingQuantityGrams)
              .round();

      subtotal += lineTotal;
    }

    return subtotal;
  }

  Future<void> _saveOrder(EditOrderData data) async {
    if (orderItems.isEmpty) {
      _showMessage('An order must contain at least one grain item.');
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

    final inputs = <OrderItemInput>[];

    for (final item in orderItems) {
      final productId = item.productId;
      final quantity = double.tryParse(item.quantityController.text.trim());

      if (productId == null) {
        _showMessage(
          'Select a grain for every item / ہر آئٹم کا اناج منتخب کریں',
        );
        return;
      }

      if (quantity == null ||
          !quantity.isFinite ||
          quantity <= 0 ||
          quantity > 1000000 ||
          (quantity * 1000).round() <= 0) {
        _showMessage(
          'Enter valid weights for every item / ہر آئٹم کا درست وزن درج کریں',
        );
        return;
      }

      inputs.add(
        OrderItemInput(
          productId: productId,
          quantityGrams: (quantity * 1000).round(),
        ),
      );
    }

    setState(() {
      isSaving = true;
    });

    try {
      final database = ref.read(appDatabaseProvider);

      await database.updateOrder(
        orderId: widget.orderId,
        customerId: selectedCustomerId,
        items: inputs,
        additionalChargesInPaisa: (additionalCharges * 100).round(),
      );

      ref.invalidate(editOrderDataProvider(widget.orderId));

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Order updated successfully / آرڈر اپ ڈیٹ ہو گیا'),
        ),
      );

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      _showMessage('Unable to update order / آرڈر اپ ڈیٹ نہیں ہو سکا: $error');
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  Widget _errorView(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 44, color: Colors.red),
            const SizedBox(height: 12),
            const Text(
              'Unable to load order / آرڈر لوڈ نہیں ہو سکا',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () {
                ref.invalidate(editOrderDataProvider(widget.orderId));
              },
              child: const Text('Try Again / دوبارہ کوشش کریں'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, String urdu, IconData icon) {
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
                urdu,
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _summaryRow(String title, String value, {bool isTotal = false}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: isTotal ? 18 : 14,
            color: isTotal ? const Color(0xFF245C43) : null,
          ),
        ),
      ],
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

String _formatMoney(int paisa) {
  return 'Rs. ${(paisa / 100).toStringAsFixed(2)}';
}
