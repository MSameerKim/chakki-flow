import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Management / مصنوعات کا انتظام'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Manage your products / اپنی مصنوعات کا انتظام کریں',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Add products and manage their prices and pricing units.\n'
              'مصنوعات شامل کریں اور ان کی قیمتیں اور پیمائشی اکائیاں منظم کریں۔',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),

            Expanded(
              child: productsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => Center(
                  child: Text(
                    'Unable to load products.\n'
                    'مصنوعات لوڈ نہیں ہو سکیں۔\n$error',
                    textAlign: TextAlign.center,
                  ),
                ),
                data: (products) {
                  if (products.isEmpty) {
                    return const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 48,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'No products added yet.\n'
                            'ابھی تک کوئی پروڈکٹ شامل نہیں کی گئی۔',
                            style: TextStyle(fontSize: 16),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Your saved products will appear here.\n'
                            'آپ کی محفوظ کردہ مصنوعات یہاں نظر آئیں گی۔',
                            style: TextStyle(color: Colors.grey),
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
                                  product.isActive ? 'Active' : 'Inactive',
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
                            'Rs. $priceInRupees per '
                            '$pricingQuantityKg kg',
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
                                  builder: (context) => AlertDialog(
                                    title: Text(
                                      isActivating
                                          ? 'Activate Product'
                                          : 'Deactivate Product',
                                    ),
                                    content: Text(
                                      isActivating
                                          ? 'Do you want to activate ${product.name} again?'
                                          : 'Are you sure you want to deactivate ${product.name}?',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text('Cancel'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: Text(
                                          isActivating
                                              ? 'Activate'
                                              : 'Deactivate',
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
                                              ? 'Product activated successfully.'
                                              : 'Product deactivated successfully.',
                                        ),
                                      ),
                                    );
                                  }
                                } catch (error) {
                                  if (!context.mounted) return;

                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Unable to update product status: $error',
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                            itemBuilder: (context) => [
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit Product / ترمیم کریں'),
                              ),
                              PopupMenuItem(
                                value: product.isActive
                                    ? 'deactivate'
                                    : 'activate',
                                child: Text(
                                  product.isActive
                                      ? 'Deactivate Product / غیر فعال کریں'
                                      : 'Activate Product / دوبارہ فعال کریں',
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
                label: const Text('Add Product / پروڈکٹ شامل کریں'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
