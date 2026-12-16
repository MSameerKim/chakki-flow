import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chakki_flow/core/database/app_database.dart';
import 'package:chakki_flow/features/orders/models/order_item_input.dart';
import 'package:chakki_flow/features/settings/services/backup_service.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  group('BackupService', () {
    test('creates a backup containing all database records', () async {
      final productId = await database.addProduct(
        ProductsCompanion.insert(
          name: 'Wheat',
          priceInPaisa: 140000,
          pricingQuantityGrams: 10000,
        ),
      );

      final customerId = await database.addCustomer(
        CustomersCompanion.insert(
          name: 'Ali',
          phoneNumber: const Value('03001234567'),
        ),
      );

      final orderId = await database.createOrder(
        customerId: customerId,
        items: [OrderItemInput(productId: productId, quantityGrams: 10000)],
      );

      await database.addPayment(
        orderId: orderId,
        amountInPaisa: 50000,
        note: 'Advance payment',
      );

      final backup = await BackupService.createBackup(database);

      expect(backup, contains('"appIdentifier": "ChakkiFlow"'));
      expect(backup, contains('"name": "Wheat"'));
      expect(backup, contains('"name": "Ali"'));
      expect(backup, contains('"invoiceNumber"'));
      expect(backup, contains('"orderItems"'));
      expect(backup, contains('"amountInPaisa": 50000'));
    });

    test('restores all records and preserves their IDs', () async {
      final productId = await database.addProduct(
        ProductsCompanion.insert(
          name: 'Wheat',
          priceInPaisa: 140000,
          pricingQuantityGrams: 10000,
        ),
      );

      final customerId = await database.addCustomer(
        CustomersCompanion.insert(
          name: 'Ali',
          phoneNumber: const Value('03001234567'),
        ),
      );

      final orderId = await database.createOrder(
        customerId: customerId,
        items: [OrderItemInput(productId: productId, quantityGrams: 10000)],
      );

      await database.addPayment(
        orderId: orderId,
        amountInPaisa: 50000,
        note: 'Advance payment',
      );

      final backup = await BackupService.createBackup(database);

      // Clear the database through the restore process using an empty backup.
      final emptyBackup = await _createEmptyBackup();
      await BackupService.restoreBackup(database, emptyBackup);

      expect(await database.getAllProducts(), isEmpty);
      expect(await database.getAllCustomers(), isEmpty);
      expect(await database.getAllOrders(), isEmpty);

      await BackupService.restoreBackup(database, backup);

      final products = await database.getAllProducts();
      final customers = await database.getAllCustomers();
      final orders = await database.getAllOrders();
      final orderItems = await database.getOrderItems(orderId);
      final payments = await database.getPaymentsForOrder(orderId);

      expect(products.length, 1);
      expect(products.first.id, productId);
      expect(products.first.name, 'Wheat');

      expect(customers.length, 1);
      expect(customers.first.id, customerId);
      expect(customers.first.name, 'Ali');

      expect(orders.length, 1);
      expect(orders.first.id, orderId);
      expect(orders.first.customerId, customerId);

      expect(orderItems.length, 1);
      expect(orderItems.first.productId, productId);

      expect(payments.length, 1);
      expect(payments.first.amountInPaisa, 50000);
      expect(payments.first.note, 'Advance payment');
    });

    test('rejects invalid JSON without changing existing data', () async {
      await database.addProduct(
        ProductsCompanion.insert(
          name: 'Wheat',
          priceInPaisa: 140000,
          pricingQuantityGrams: 10000,
        ),
      );

      await expectLater(
        BackupService.restoreBackup(database, 'not valid json'),
        throwsA(isA<FormatException>()),
      );

      final products = await database.getAllProducts();

      expect(products.length, 1);
      expect(products.first.name, 'Wheat');
    });

    test('rejects a backup from another application', () async {
      final backup = await _createEmptyBackup();
      final modifiedBackup = backup.replaceFirst(
        '"ChakkiFlow"',
        '"AnotherApp"',
      );

      await expectLater(
        BackupService.restoreBackup(database, modifiedBackup),
        throwsA(isA<FormatException>()),
      );
    });
  });
}

Future<String> _createEmptyBackup() async {
  return '''
{
  "appIdentifier": "ChakkiFlow",
  "backupFormatVersion": 1,
  "schemaVersion": 4,
  "createdAt": "${DateTime.now().toIso8601String()}",
  "products": [],
  "customers": [],
  "orders": [],
  "orderItems": [],
  "payments": []
}
''';
}
