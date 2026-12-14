import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:chakki_flow/core/database/app_database.dart';
import 'package:chakki_flow/features/orders/models/order_item_input.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('creates an order with the correct product price', () async {
    // Arrange: Add wheat at Rs. 1,400 per 10 kg.
    final productId = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Wheat',
        priceInPaisa: 140000,
        pricingQuantityGrams: 10000,
      ),
    );

    // Act: Create an order for 25 kg of wheat.
    final orderId = await database.createOrder(
      items: [OrderItemInput(productId: productId, quantityGrams: 25000)],
    );

    // Retrieve the saved order and its items.
    final order = await database.getOrderById(orderId);
    final orderItems = await database.getOrderItems(orderId);

    // Assert: 25 kg at Rs. 1,400 per 10 kg = Rs. 3,500.
    expect(order, isNotNull);
    expect(order!.totalInPaisa, 350000);

    expect(orderItems.length, 1);
    expect(orderItems.first.productName, 'Wheat');
    expect(orderItems.first.quantityGrams, 25000);
    expect(orderItems.first.lineTotalInPaisa, 350000);
  });

  test('creates an order with multiple products', () async {
    // Arrange: Add three products.
    final wheatId = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Wheat',
        priceInPaisa: 140000,
        pricingQuantityGrams: 10000,
      ),
    );

    final riceId = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Rice',
        priceInPaisa: 200000,
        pricingQuantityGrams: 10000,
      ),
    );

    final cornId = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Corn',
        priceInPaisa: 100000,
        pricingQuantityGrams: 10000,
      ),
    );

    // Act: Create one order containing all three products.
    final orderId = await database.createOrder(
      items: [
        OrderItemInput(productId: wheatId, quantityGrams: 25000),
        OrderItemInput(productId: riceId, quantityGrams: 5000),
        OrderItemInput(productId: cornId, quantityGrams: 10000),
      ],
    );

    final order = await database.getOrderById(orderId);
    final items = await database.getOrderItems(orderId);

    // Assert: Wheat 3500 + Rice 1000 + Corn 1000 = 5500.
    expect(order, isNotNull);
    expect(order!.totalInPaisa, 550000);
    expect(items.length, 3);

    expect(items[0].productName, 'Wheat');
    expect(items[1].productName, 'Rice');
    expect(items[2].productName, 'Corn');
  });

  test('preserves historical product price after product update', () async {
    // Arrange: Create wheat at Rs. 1,400 per 10 kg.
    final productId = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Wheat',
        priceInPaisa: 140000,
        pricingQuantityGrams: 10000,
      ),
    );

    // Create an order for 25 kg.
    final orderId = await database.createOrder(
      items: [OrderItemInput(productId: productId, quantityGrams: 25000)],
    );

    // Change the current wheat price to Rs. 1,600 per 10 kg.
    await database.updateProduct(
      productId,
      ProductsCompanion(priceInPaisa: const Value(160000)),
    );

    // Retrieve the original order.
    final order = await database.getOrderById(orderId);
    final items = await database.getOrderItems(orderId);

    // The old invoice must retain the original price.
    expect(order, isNotNull);
    expect(order!.totalInPaisa, 350000);

    expect(items.first.priceInPaisa, 140000);
    expect(items.first.lineTotalInPaisa, 350000);
  });

  test('does not save an order when one product is invalid', () async {
    final wheatId = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Wheat',
        priceInPaisa: 140000,
        pricingQuantityGrams: 10000,
      ),
    );

    await expectLater(
      database.createOrder(
        items: [
          OrderItemInput(productId: wheatId, quantityGrams: 25000),
          const OrderItemInput(productId: 99999, quantityGrams: 5000),
        ],
      ),
      throwsA(anything),
    );

    // No order should have been saved.
    expect(await database.getAllOrders(), isEmpty);
  });

  test('adds additional charges to the order total', () async {
    // Arrange: Add wheat and rice.
    final wheatId = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Wheat',
        priceInPaisa: 140000,
        pricingQuantityGrams: 10000,
      ),
    );

    final riceId = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Rice',
        priceInPaisa: 200000,
        pricingQuantityGrams: 10000,
      ),
    );

    // Act: Create an order with Rs. 100 additional charges.
    final orderId = await database.createOrder(
      items: [
        OrderItemInput(productId: wheatId, quantityGrams: 25000),
        OrderItemInput(productId: riceId, quantityGrams: 5000),
      ],
      additionalChargesInPaisa: 10000,
    );

    final order = await database.getOrderById(orderId);
    final items = await database.getOrderItems(orderId);

    // Assert:
    // Wheat = Rs. 3,500
    // Rice = Rs. 1,000
    // Additional charges = Rs. 100
    // Total = Rs. 4,600
    expect(order, isNotNull);
    expect(order!.additionalChargesInPaisa, 10000);
    expect(order.totalInPaisa, 460000);
    expect(items.length, 2);
  });

  test('preserves customer details in the order snapshot', () async {
    // Arrange: Create a customer.
    final customerId = await database.addCustomer(
      CustomersCompanion.insert(
        name: 'Ali',
        phoneNumber: const Value('03001234567'),
      ),
    );

    // Add a product.
    final productId = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Wheat',
        priceInPaisa: 140000,
        pricingQuantityGrams: 10000,
      ),
    );

    // Create an order for this customer.
    final orderId = await database.createOrder(
      customerId: customerId,
      items: [OrderItemInput(productId: productId, quantityGrams: 10000)],
    );

    // Change the customer's profile.
    await database.updateCustomer(
      customerId,
      CustomersCompanion(
        name: const Value('Ali Ahmed'),
        phoneNumber: const Value('03111234567'),
      ),
    );

    // Retrieve the original order.
    final order = await database.getOrderById(orderId);

    // Original customer details must remain unchanged.
    expect(order, isNotNull);
    expect(order!.customerName, 'Ali');
    expect(order.customerPhone, '03001234567');
  });

  test('creates an order without a registered customer', () async {
    // Arrange: Add a product.
    final productId = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Wheat',
        priceInPaisa: 140000,
        pricingQuantityGrams: 10000,
      ),
    );

    // Act: Create an order without customerId.
    final orderId = await database.createOrder(
      items: [OrderItemInput(productId: productId, quantityGrams: 20000)],
    );

    final order = await database.getOrderById(orderId);

    // Assert: Order exists without customer information.
    expect(order, isNotNull);
    expect(order!.customerId, isNull);
    expect(order.customerName, isNull);
    expect(order.customerPhone, isNull);
    expect(order.totalInPaisa, 280000);
  });
}
