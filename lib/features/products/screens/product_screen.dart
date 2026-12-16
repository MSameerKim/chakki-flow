import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/localization/app_language.dart';
import 'add_product_screen.dart';
import 'edit_product_screen.dart';

// Fetch all products, including active and inactive products.
final allProductsProvider = FutureProvider.autoDispose<List<Product>>((
  ref,
) async {
  final database = ref.watch(appDatabaseProvider);
  return database.getAllProducts();
});

class ProductScreen extends ConsumerWidget {
  const ProductScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(allProductsProvider);
    final languageState = ref.watch(appLanguageProvider);
    final isUrdu = languageState.value == AppLanguage.urdu;

    String text(String english, String urdu) {
      return isUrdu ? urdu : english;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(text('Product Management', 'مصنوعات کا انتظام')),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text('Manage your products', 'اپنی مصنوعات کا انتظام کریں'),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              text(
                'Add products and manage their prices and pricing units.',
                'مصنوعات شامل کریں اور ان کی قیمتیں اور پیمائشی اکائیاں منظم کریں۔',
              ),
              textAlign: TextAlign.start,
            ),
            const SizedBox(height: 20),
            Expanded(
              child: productsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => Center(
                  child: Text(
                    text(
                      'Unable to load products. Please try again.',
                      'مصنوعات لوڈ نہیں ہو سکیں۔ براہِ کرم دوبارہ کوشش کریں۔',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                data: (products) {
                  if (products.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.inventory_2_outlined,
                            size: 48,
                            color: Colors.grey,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            text(
                              'No products added yet.',
                              'ابھی تک کوئی پروڈکٹ شامل نہیں کی گئی۔',
                            ),
                            style: const TextStyle(fontSize: 16),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            text(
                              'Your saved products will appear here.',
                              'آپ کی محفوظ کردہ مصنوعات یہاں نظر آئیں گی۔',
                            ),
                            style: const TextStyle(color: Colors.grey),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.separated(
                    itemCount: products.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final product = products[index];

                      final priceInRupees = (product.priceInPaisa / 100)
                          .toStringAsFixed(2);

                      final pricingQuantityKg =
                          product.pricingQuantityGrams / 1000;

                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: product.isActive
                                ? Colors.green.withValues(alpha: 0.12)
                                : Colors.grey.withValues(alpha: 0.12),
                            child: Icon(
                              Icons.grain,
                              color: product.isActive
                                  ? Colors.green
                                  : Colors.grey,
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  product.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Chip(
                                label: Text(
                                  product.isActive
                                      ? text('Active', 'فعال')
                                      : text('Inactive', 'غیر فعال'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: product.isActive
                                        ? Colors.green.shade800
                                        : Colors.grey.shade800,
                                  ),
                                ),
                                backgroundColor: product.isActive
                                    ? Colors.green.withValues(alpha: 0.12)
                                    : Colors.grey.withValues(alpha: 0.15),
                                side: BorderSide.none,
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                          subtitle: Text(
                            isUrdu
                                ? '$priceInRupees روپے فی $pricingQuantityKg کلوگرام'
                                : 'Rs. $priceInRupees per $pricingQuantityKg kg',
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) async {
                              if (value == 'edit') {
                                final updated = await Navigator.push<bool>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        EditProductScreen(product: product),
                                  ),
                                );

                                if (!context.mounted) return;

                                if (updated == true) {
                                  ref.invalidate(allProductsProvider);
                                }

                                return;
                              }

                              if (value == 'deactivate' ||
                                  value == 'activate') {
                                final isActivating = value == 'activate';

                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (dialogContext) => AlertDialog(
                                    title: Text(
                                      isActivating
                                          ? text(
                                              'Activate Product',
                                              'پروڈکٹ دوبارہ فعال کریں',
                                            )
                                          : text(
                                              'Deactivate Product',
                                              'پروڈکٹ غیر فعال کریں',
                                            ),
                                    ),
                                    content: Text(
                                      isActivating
                                          ? text(
                                              'Do you want to activate ${product.name} again?',
                                              'کیا آپ ${product.name} کو دوبارہ فعال کرنا چاہتے ہیں؟',
                                            )
                                          : text(
                                              'Are you sure you want to deactivate ${product.name}?',
                                              'کیا آپ واقعی ${product.name} کو غیر فعال کرنا چاہتے ہیں؟',
                                            ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(dialogContext, false),
                                        child: Text(
                                          text('Cancel', 'منسوخ کریں'),
                                        ),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(dialogContext, true),
                                        child: Text(
                                          isActivating
                                              ? text('Activate', 'فعال کریں')
                                              : text(
                                                  'Deactivate',
                                                  'غیر فعال کریں',
                                                ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );

                                if (confirmed != true || !context.mounted) {
                                  return;
                                }

                                try {
                                  final database = ref.read(
                                    appDatabaseProvider,
                                  );

                                  final success = isActivating
                                      ? await database.activateProduct(
                                          product.id,
                                        )
                                      : await database.deactivateProduct(
                                          product.id,
                                        );

                                  if (!context.mounted) return;

                                  if (success) {
                                    ref.invalidate(allProductsProvider);

                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          isActivating
                                              ? text(
                                                  'Product activated successfully.',
                                                  'پروڈکٹ کامیابی سے فعال ہو گئی۔',
                                                )
                                              : text(
                                                  'Product deactivated successfully.',
                                                  'پروڈکٹ کامیابی سے غیر فعال ہو گئی۔',
                                                ),
                                        ),
                                      ),
                                    );
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          text(
                                            'Unable to update product status.',
                                            'پروڈکٹ کی حالت تبدیل نہیں ہو سکی۔',
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                } catch (_) {
                                  if (!context.mounted) return;

                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        text(
                                          'Unable to update product status. Please try again.',
                                          'پروڈکٹ کی حالت تبدیل نہیں ہو سکی۔ براہِ کرم دوبارہ کوشش کریں۔',
                                        ),
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                            itemBuilder: (context) => [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text(
                                  text('Edit Product', 'پروڈکٹ میں ترمیم کریں'),
                                ),
                              ),
                              PopupMenuItem(
                                value: product.isActive
                                    ? 'deactivate'
                                    : 'activate',
                                child: Text(
                                  product.isActive
                                      ? text(
                                          'Deactivate Product',
                                          'پروڈکٹ غیر فعال کریں',
                                        )
                                      : text(
                                          'Activate Product',
                                          'پروڈکٹ دوبارہ فعال کریں',
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () async {
                  final productSaved = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AddProductScreen(),
                    ),
                  );

                  if (!context.mounted) return;

                  if (productSaved == true) {
                    ref.invalidate(allProductsProvider);
                  }
                },
                icon: const Icon(Icons.add),
                label: Text(text('Add Product', 'پروڈکٹ شامل کریں')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
