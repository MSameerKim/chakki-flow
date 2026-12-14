import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';

class AddProductScreen extends ConsumerStatefulWidget {
  const AddProductScreen({super.key});

  @override
  ConsumerState<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends ConsumerState<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _quantityController = TextEditingController();

  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  int? _parsePriceInPaisa(String value) {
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

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final name = _nameController.text.trim();
    final priceInPaisa = _parsePriceInPaisa(_priceController.text);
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

      // Check whether this product name already exists.
      final nameExists = await database.productNameExists(name);

      if (!mounted) return;

      if (nameExists) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'This product already exists! / یہ پروڈکٹ پہلے سے موجود ہے!',
            ),
          ),
        );
        return;
      }

      // Save the product if its name is unique.
      await database.addProduct(
        ProductsCompanion.insert(
          name: name,
          priceInPaisa: priceInPaisa,
          pricingQuantityGrams: quantityGrams,
        ),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Product saved successfully! / پروڈکٹ کامیابی سے محفوظ ہو گئی!',
          ),
        ),
      );

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to save product: $error')));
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
      appBar: AppBar(title: const Text('Add Product / پروڈکٹ شامل کریں')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              const Text(
                'Enter product details / مصنوعات کی تفصیلات درج کریں',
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
                    return 'Enter product name / پروڈکٹ کا نام درج کریں';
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
                  hintText: 'Example: 1400 or 1400.50',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final price = _parsePriceInPaisa(value ?? '');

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
                  hintText: 'Example: 10',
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
                  onPressed: _isSaving ? null : _saveProduct,
                  child: _isSaving
                      ? const CircularProgressIndicator()
                      : const Text('Save Product / پروڈکٹ محفوظ کریں'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
