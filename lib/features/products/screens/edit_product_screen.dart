import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';

class EditProductScreen extends ConsumerStatefulWidget {
  final Product product;

  const EditProductScreen({super.key, required this.product});

  @override
  ConsumerState<EditProductScreen> createState() => _EditProductScreenState();
}

class _EditProductScreenState extends ConsumerState<EditProductScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _quantityController;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(text: widget.product.name);

    _priceController = TextEditingController(
      text: (widget.product.priceInPaisa / 100).toStringAsFixed(2),
    );

    _quantityController = TextEditingController(
      text: (widget.product.pricingQuantityGrams / 1000).toString(),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  int? _parsePrice(String value) {
    final parts = value.trim().split('.');

    if (parts.length > 2 || !RegExp(r'^\d+$').hasMatch(parts[0])) {
      return null;
    }

    final decimal = parts.length == 2 ? parts[1] : '';

    if (decimal.length > 2 ||
        (decimal.isNotEmpty && !RegExp(r'^\d+$').hasMatch(decimal))) {
      return null;
    }

    final rupees = int.tryParse(parts[0]);
    final paisa = int.tryParse(decimal.padRight(2, '0'));

    if (rupees == null || paisa == null) {
      return null;
    }

    return rupees * 100 + paisa;
  }

  Future<void> _updateProduct() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final name = _nameController.text.trim();
    final priceInPaisa = _parsePrice(_priceController.text);
    final quantityKg = double.tryParse(_quantityController.text.trim());

    if (priceInPaisa == null ||
        priceInPaisa <= 0 ||
        quantityKg == null ||
        !quantityKg.isFinite ||
        quantityKg <= 0) {
      return;
    }

    final quantityGrams = (quantityKg * 1000).round();

    if (quantityGrams <= 0) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final database = ref.read(appDatabaseProvider);

      // Check for duplicate names, excluding the current product.
      final nameExists = await database.productNameExists(
        name,
        excludingId: widget.product.id,
      );

      if (!mounted) return;

      if (nameExists) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'This product name already exists! / اس نام کی پروڈکٹ پہلے سے موجود ہے!',
            ),
          ),
        );
        return;
      }

      // Update the product after validation.
      await database.updateProduct(
        widget.product.id,
        ProductsCompanion(
          name: Value(name),
          priceInPaisa: Value(priceInPaisa),
          pricingQuantityGrams: Value(quantityGrams),
        ),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Product updated successfully! / پروڈکٹ کامیابی سے اپ ڈیٹ ہو گئی!',
          ),
        ),
      );

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to update product: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Product / پروڈکٹ میں ترمیم کریں')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              const Text(
                'Update product details / مصنوعات کی تفصیلات تبدیل کریں',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),

              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Product Name / پروڈکٹ کا نام',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter product name / نام درج کریں';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _priceController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Price in Rs. / قیمت',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final price = _parsePrice(value ?? '');

                  if (price == null || price <= 0) {
                    return 'Enter a valid price / درست قیمت درج کریں';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _quantityController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Pricing Quantity (kg) / قیمت کی مقدار',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final quantity = double.tryParse(value?.trim() ?? '');

                  if (quantity == null ||
                      !quantity.isFinite ||
                      quantity <= 0 ||
                      (quantity * 1000).round() <= 0) {
                    return 'Enter a valid quantity / درست مقدار درج کریں';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isSaving ? null : _updateProduct,
                  child: _isSaving
                      ? const CircularProgressIndicator()
                      : const Text('Update Product / پروڈکٹ اپ ڈیٹ کریں'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
