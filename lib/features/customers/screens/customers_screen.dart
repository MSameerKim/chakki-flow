import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/localization/app_language.dart';

// Loads customers and supports searching.
final customersProvider = FutureProvider.autoDispose
    .family<List<Customer>, String>((ref, query) async {
      final database = ref.watch(appDatabaseProvider);

      if (query.trim().isEmpty) {
        return database.getAllCustomers();
      }

      return database.searchCustomers(query);
    });

class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  String _searchQuery = '';

  bool get _isUrdu => Localizations.localeOf(context).languageCode == 'ur';

  String _text(String english, String urdu) {
    return _isUrdu ? urdu : english;
  }

  Future<void> _showAddCustomerDialog() async {
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    try {
      final result = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(_text('Add Customer', 'نیا گاہک شامل کریں')),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: _text('Customer Name', 'گاہک کا نام'),
                      border: const OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return _text(
                          'Enter customer name',
                          'گاہک کا نام درج کریں',
                        );
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: _text(
                        'Phone Number (Optional)',
                        'فون نمبر (اختیاری)',
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(_text('Cancel', 'منسوخ کریں')),
              ),
              FilledButton(
                onPressed: () {
                  if (!formKey.currentState!.validate()) {
                    return;
                  }

                  Navigator.pop(dialogContext, {
                    'name': nameController.text.trim(),
                    'phone': phoneController.text.trim(),
                  });
                },
                child: Text(_text('Save', 'محفوظ کریں')),
              ),
            ],
          );
        },
      );

      if (result == null || !mounted) return;

      final database = ref.read(appDatabaseProvider);
      final phone = result['phone']!;

      await database.addCustomer(
        CustomersCompanion.insert(
          name: result['name']!,
          phoneNumber: Value(phone.isEmpty ? null : phone),
        ),
      );

      if (!mounted) return;

      ref.invalidate(customersProvider);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _text(
              'Customer added successfully!',
              'گاہک کامیابی سے محفوظ ہو گیا!',
            ),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _text(
              'Unable to add customer. Please try again.',
              'گاہک محفوظ نہیں ہو سکا۔ براہِ کرم دوبارہ کوشش کریں۔',
            ),
          ),
        ),
      );
    } finally {
      nameController.dispose();
      phoneController.dispose();
    }
  }

  Future<void> _showEditCustomerDialog(Customer customer) async {
    final nameController = TextEditingController(text: customer.name);
    final phoneController = TextEditingController(
      text: customer.phoneNumber ?? '',
    );
    final formKey = GlobalKey<FormState>();

    try {
      final result = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(_text('Edit Customer', 'گاہک میں ترمیم کریں')),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: _text('Customer Name', 'گاہک کا نام'),
                      border: const OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return _text(
                          'Enter customer name',
                          'گاہک کا نام درج کریں',
                        );
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: _text(
                        'Phone Number (Optional)',
                        'فون نمبر (اختیاری)',
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(_text('Cancel', 'منسوخ کریں')),
              ),
              FilledButton(
                onPressed: () {
                  if (!formKey.currentState!.validate()) {
                    return;
                  }

                  Navigator.pop(dialogContext, {
                    'name': nameController.text.trim(),
                    'phone': phoneController.text.trim(),
                  });
                },
                child: Text(_text('Update', 'اپ ڈیٹ کریں')),
              ),
            ],
          );
        },
      );

      if (result == null || !mounted) return;

      final database = ref.read(appDatabaseProvider);
      final phone = result['phone']!;

      await database.updateCustomer(
        customer.id,
        CustomersCompanion(
          name: Value(result['name']!),
          phoneNumber: Value(phone.isEmpty ? null : phone),
        ),
      );

      if (!mounted) return;

      ref.invalidate(customersProvider);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _text(
              'Customer updated successfully!',
              'گاہک کا ریکارڈ کامیابی سے اپ ڈیٹ ہو گیا!',
            ),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _text(
              'Unable to update customer. Please try again.',
              'گاہک کا ریکارڈ اپ ڈیٹ نہیں ہو سکا۔ براہِ کرم دوبارہ کوشش کریں۔',
            ),
          ),
        ),
      );
    } finally {
      nameController.dispose();
      phoneController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appLanguageProvider);

    final customersAsync = ref.watch(customersProvider(_searchQuery));

    return Scaffold(
      appBar: AppBar(title: Text(_text('Customers', 'گاہک'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddCustomerDialog,
        icon: const Icon(Icons.person_add),
        label: Text(_text('Add Customer', 'نیا گاہک شامل کریں')),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                });
              },
              decoration: InputDecoration(
                hintText: _text(
                  'Search name or phone',
                  'نام یا فون نمبر تلاش کریں',
                ),
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: customersAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => Center(
                  child: Text(
                    _text(
                      'Unable to load customers. Please try again.',
                      'گاہکوں کا ریکارڈ لوڈ نہیں ہو سکا۔ براہِ کرم دوبارہ کوشش کریں۔',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                data: (customers) {
                  if (customers.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.people_outline,
                            size: 60,
                            color: Colors.grey,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _searchQuery.isEmpty
                                ? _text(
                                    'No customers yet',
                                    'ابھی کوئی گاہک موجود نہیں',
                                  )
                                : _text(
                                    'No matching customers found',
                                    'کوئی متعلقہ گاہک نہیں ملا',
                                  ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _text(
                              'Customer records will appear here.',
                              'گاہکوں کا ریکارڈ یہاں دکھائی دے گا۔',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.separated(
                    itemCount: customers.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final customer = customers[index];

                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            child: Text(customer.name[0].toUpperCase()),
                          ),
                          title: Text(
                            customer.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            customer.phoneNumber ??
                                _text(
                                  'Phone not provided',
                                  'فون نمبر درج نہیں',
                                ),
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'edit') {
                                _showEditCustomerDialog(customer);
                              }
                            },
                            itemBuilder: (context) => [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text(
                                  _text('Edit Customer', 'گاہک میں ترمیم کریں'),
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
          ],
        ),
      ),
    );
  }
}
