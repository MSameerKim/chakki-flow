import 'package:flutter_test/flutter_test.dart';
import 'package:chakki_flow/features/products/models/product.dart';

void main() {
  group('Product price calculation', () {
    const wheat = ProductModel(
      id: '1',
      name: 'Wheat',
      priceInPaisa: 140000,
      pricingQuantityKg: 10,
    );

    test('calculates price for 25 kg of wheat', () {
      final result = wheat.calculatePriceInPaisa(25);

      expect(result, 350000);
    });

    test('calculates price for 5 kg of wheat', () {
      final result = wheat.calculatePriceInPaisa(5);

      expect(result, 70000);
    });

    test('rejects zero quantity', () {
      expect(() => wheat.calculatePriceInPaisa(0), throwsArgumentError);
    });
  });
}
