
import 'package:flutter_test/flutter_test.dart';
import 'package:chakki_flow/core/database/app_database.dart';
import 'package:drift/native.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('adds and retrieves a product', () async {
    await database.addProduct(
      ProductsCompanion.insert(
        name: 'Wheat',
        priceInPaisa: 140000,
        pricingQuantityGrams: 10000,
      ),
    );

    final products = await database.getActiveProducts();

    expect(products.length, 1);
    expect(products.first.name, 'Wheat');
    expect(products.first.priceInPaisa, 140000);
    expect(products.first.pricingQuantityGrams, 10000);
  });

  test('deactivates a product without deleting it', () async {
    final id = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Rice',
        priceInPaisa: 200000,
        pricingQuantityGrams: 10000,
      ),
    );

    await database.deactivateProduct(id);

    expect(await database.getActiveProducts(), isEmpty);
    expect((await database.getAllProducts()).length, 1);
  });
}
