import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/localization/app_language.dart';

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

  bool get _isUrdu => ref.read(appLanguageProvider).value == AppLanguage.urdu;

  String _text(String english, String urdu) {
    return _isUrdu ? urdu : english;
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

      final nameExists = await database.productNameExists(
        name,
        excludingId: widget.product.id,
      );

      if (!mounted) return;

      if (nameExists) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _text(
                'This product name already exists!',
                'اس نام کی پروڈکٹ پہلے سے موجود ہے!',
              ),
            ),
          ),
        );
        return;
      }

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
        SnackBar(
          content: Text(
            _text(
              'Product updated successfully!',
              'پروڈکٹ کامیابی سے اپ ڈیٹ ہو گئی!',
            ),
          ),
        ),
      );

      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _text(
              'Unable to update product. Please try again.',
              'پروڈکٹ اپ ڈیٹ نہیں ہو سکی۔ براہِ کرم دوبارہ کوشش کریں۔',
            ),
          ),
        ),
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
    final languageState = ref.watch(appLanguageProvider);
    final isUrdu = languageState.value == AppLanguage.urdu;

    String text(String english, String urdu) {
      return isUrdu ? urdu : english;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(text('Edit Product', 'پروڈکٹ میں ترمیم کریں')),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              Text(
                text('Update product details', 'پروڈکٹ کی تفصیلات تبدیل کریں'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),

              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: text('Product Name', 'پروڈکٹ کا نام'),
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return text('Enter product name', 'پروڈکٹ کا نام درج کریں');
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
                decoration: InputDecoration(
                  labelText: text('Price in Rs.', 'قیمت (روپے)'),
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  final price = _parsePrice(value ?? '');

                  if (price == null || price <= 0) {
                    return text('Enter a valid price', 'درست قیمت درج کریں');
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
                decoration: InputDecoration(
                  labelText: text(
                    'Pricing Quantity (kg)',
                    'قیمت کے لیے مقدار (کلوگرام)',
                  ),
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  final quantity = double.tryParse(value?.trim() ?? '');

                  if (quantity == null ||
                      !quantity.isFinite ||
                      quantity <= 0 ||
                      (quantity * 1000).round() <= 0) {
                    return text(
                      'Enter a valid quantity',
                      'درست مقدار درج کریں',
                    );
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
                      : Text(text('Update Product', 'پروڈکٹ اپ ڈیٹ کریں')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
