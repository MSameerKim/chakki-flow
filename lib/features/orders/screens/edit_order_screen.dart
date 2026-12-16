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

  bool get isUrdu => Localizations.localeOf(context).languageCode == 'ur';

  String _t(String english, String urdu) {
    return isUrdu ? urdu : english;
  }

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
        title: Text(
          _t('Edit Order', 'آرڈر میں ترمیم'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: dataAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => _errorView(),
        data: (data) {
          if (!isInitialized) {
            _initialize(data);
          }

          if (data.order.deliveredAt != null ||
              data.order.processingStatus == 'Delivered') {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _t(
                    'Delivered orders cannot be edited.',
                    'حوالے کیے گئے آرڈر میں ترمیم نہیں ہو سکتی۔',
                  ),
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
                  Text(
                    _t('Invoice', 'انوائس'),
                    style: const TextStyle(color: Colors.grey),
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
                  Text(
                    _t(
                      'The original invoice number and order date will remain unchanged.',
                      'اصل انوائس نمبر اور آرڈر کی تاریخ تبدیل نہیں ہوں گے۔',
                    ),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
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
                decoration: InputDecoration(
                  labelText: _t('Customer', 'گاہک'),
                  border: const OutlineInputBorder(),
                ),
                items: [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(_t('Walk-in Customer', 'عام گاہک')),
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
                            isUrdu ? 'اناج ${index + 1}' : 'Grain ${index + 1}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton(
                          tooltip: _t('Remove', 'ہٹائیں'),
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
                      decoration: InputDecoration(
                        labelText: _t('Grain Type', 'اناج کی قسم'),
                        border: const OutlineInputBorder(),
                      ),
                      hint: Text(_t('Select grain', 'اناج منتخب کریں')),
                      items: data.products.map((product) {
                        return DropdownMenuItem<int?>(
                          value: product.id,
                          child: Text(
                            '${product.name} — ${product.isActive ? _t("Active", "فعال") : _t("Inactive", "غیر فعال")}',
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
                      decoration: InputDecoration(
                        labelText: _t(
                          'Received Weight (kg)',
                          'موصول شدہ وزن (کلوگرام)',
                        ),
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.scale_outlined),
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
                  Text(
                    _t('Add Another Grain', 'مزید اناج شامل کریں'),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: selectedProductId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: _t('Grain Type', 'اناج کی قسم'),
                      border: const OutlineInputBorder(),
                    ),
                    hint: Text(_t('Select grain', 'اناج منتخب کریں')),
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
                    decoration: InputDecoration(
                      labelText: _t(
                        'Received Weight (kg)',
                        'موصول شدہ وزن (کلوگرام)',
                      ),
                      hintText: _t('e.g. 25', 'مثلاً 25'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _addGrain(),
                      icon: const Icon(Icons.add),
                      label: Text(_t('Add Grain', 'اناج شامل کریں')),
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
                    _t('Processing Charges', 'پسائی کے چارجز'),
                    _formatMoney(subtotal),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: additionalChargesController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: _t(
                        'Additional Charges (Rs.)',
                        'اضافی چارجز (روپے)',
                      ),
                      border: const OutlineInputBorder(),
                      prefixText: 'Rs. ',
                    ),
                  ),
                  const Divider(height: 28),
                  _summaryRow(
                    _t('New Total', 'نئی کل رقم'),
                    _formatMoney(grandTotal),
                    isTotal: true,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _t(
              'Existing product rates are preserved when the same grain is retained. Newly added grains use their current product rates.',
              'موجودہ اناج کا پرانا ریٹ برقرار رہے گا، جبکہ نئے شامل کیے گئے اناج پر موجودہ ریٹ لاگو ہوگا۔',
            ),
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton.icon(
              onPressed: isSaving ? null : () => _saveOrder(),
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
                    ? _t('Saving...', 'محفوظ ہو رہا ہے...')
                    : _t('Save Changes', 'تبدیلیاں محفوظ کریں'),
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  void _addGrain() {
    final productId = selectedProductId;
    final quantity = double.tryParse(newQuantityController.text.trim());

    if (productId == null) {
      _showMessage(_t('Please select a grain.', 'براہ کرم اناج منتخب کریں۔'));
      return;
    }

    if (quantity == null ||
        !quantity.isFinite ||
        quantity <= 0 ||
        quantity > 1000000 ||
        (quantity * 1000).round() <= 0) {
      _showMessage(_t('Enter a valid weight.', 'درست وزن درج کریں۔'));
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

  Future<void> _saveOrder() async {
    if (orderItems.isEmpty) {
      _showMessage(
        _t(
          'An order must contain at least one grain item.',
          'آرڈر میں کم از کم ایک اناج کا اندراج ہونا ضروری ہے۔',
        ),
      );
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
        _t('Enter valid additional charges.', 'درست اضافی چارجز درج کریں۔'),
      );
      return;
    }

    final inputs = <OrderItemInput>[];

    for (final item in orderItems) {
      final productId = item.productId;
      final quantity = double.tryParse(item.quantityController.text.trim());

      if (productId == null) {
        _showMessage(
          _t(
            'Select a grain for every item.',
            'ہر آئٹم کے لیے اناج منتخب کریں۔',
          ),
        );
        return;
      }

      if (quantity == null ||
          !quantity.isFinite ||
          quantity <= 0 ||
          quantity > 1000000 ||
          (quantity * 1000).round() <= 0) {
        _showMessage(
          _t(
            'Enter a valid weight for every item.',
            'ہر آئٹم کے لیے درست وزن درج کریں۔',
          ),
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
        SnackBar(
          content: Text(
            _t('Order updated successfully.', 'آرڈر کامیابی سے اپ ڈیٹ ہو گیا۔'),
          ),
        ),
      );

      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;

      _showMessage(
        _t(
          'Unable to update order. Please try again.',
          'آرڈر اپ ڈیٹ نہیں ہو سکا۔ براہ کرم دوبارہ کوشش کریں۔',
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

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 44, color: Colors.red),
            const SizedBox(height: 12),
            Text(
              _t('Unable to load order.', 'آرڈر لوڈ نہیں ہو سکا۔'),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _t(
                'Please check your connection and try again.',
                'براہ کرم کنکشن چیک کریں اور دوبارہ کوشش کریں۔',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () {
                ref.invalidate(editOrderDataProvider(widget.orderId));
              },
              child: Text(_t('Try Again', 'دوبارہ کوشش کریں')),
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
          child: Text(
            _t(title, urdu),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatMoney(int paisa) {
    return 'Rs. ${(paisa / 100).toStringAsFixed(2)}';
  }
}
