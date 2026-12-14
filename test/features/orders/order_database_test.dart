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

  // ------------------------------------
  // ORDER CREATION TESTS
  // ------------------------------------

  test('creates an order with the correct product price', () async {
    final productId = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Wheat',
        priceInPaisa: 140000,
        pricingQuantityGrams: 10000,
      ),
    );

    final orderId = await database.createOrder(
      items: [OrderItemInput(productId: productId, quantityGrams: 25000)],
    );

    final order = await database.getOrderById(orderId);
    final orderItems = await database.getOrderItems(orderId);

    expect(order, isNotNull);
    expect(order!.totalInPaisa, 350000);
    expect(order.processingStatus, 'Received');
    expect(order.deliveredAt, isNull);
    expect(order.deliveredFlourWeightGrams, isNull);

    expect(orderItems.length, 1);
    expect(orderItems.first.productName, 'Wheat');
    expect(orderItems.first.quantityGrams, 25000);
    expect(orderItems.first.lineTotalInPaisa, 350000);
  });

  test('creates an order with multiple products', () async {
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

    final orderId = await database.createOrder(
      items: [
        OrderItemInput(productId: wheatId, quantityGrams: 25000),
        OrderItemInput(productId: riceId, quantityGrams: 5000),
        OrderItemInput(productId: cornId, quantityGrams: 10000),
      ],
    );

    final order = await database.getOrderById(orderId);
    final items = await database.getOrderItems(orderId);

    expect(order, isNotNull);
    expect(order!.totalInPaisa, 550000);
    expect(items.length, 3);

    expect(items[0].productName, 'Wheat');
    expect(items[1].productName, 'Rice');
    expect(items[2].productName, 'Corn');
  });

  test('preserves historical product price after product update', () async {
    final productId = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Wheat',
        priceInPaisa: 140000,
        pricingQuantityGrams: 10000,
      ),
    );

    final orderId = await database.createOrder(
      items: [OrderItemInput(productId: productId, quantityGrams: 25000)],
    );

    await database.updateProduct(
      productId,
      ProductsCompanion(priceInPaisa: const Value(160000)),
    );

    final order = await database.getOrderById(orderId);
    final items = await database.getOrderItems(orderId);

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

    expect(await database.getAllOrders(), isEmpty);
  });

  test('adds additional charges to the order total', () async {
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

    final orderId = await database.createOrder(
      items: [
        OrderItemInput(productId: wheatId, quantityGrams: 25000),
        OrderItemInput(productId: riceId, quantityGrams: 5000),
      ],
      additionalChargesInPaisa: 10000,
    );

    final order = await database.getOrderById(orderId);
    final items = await database.getOrderItems(orderId);

    expect(order, isNotNull);
    expect(order!.additionalChargesInPaisa, 10000);
    expect(order.totalInPaisa, 460000);
    expect(items.length, 2);
  });

  test('preserves customer details in the order snapshot', () async {
    final customerId = await database.addCustomer(
      CustomersCompanion.insert(
        name: 'Ali',
        phoneNumber: const Value('03001234567'),
      ),
    );

    final productId = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Wheat',
        priceInPaisa: 140000,
        pricingQuantityGrams: 10000,
      ),
    );

    final orderId = await database.createOrder(
      customerId: customerId,
      items: [OrderItemInput(productId: productId, quantityGrams: 10000)],
    );

    await database.updateCustomer(
      customerId,
      CustomersCompanion(
        name: const Value('Ali Ahmed'),
        phoneNumber: const Value('03111234567'),
      ),
    );

    final order = await database.getOrderById(orderId);

    expect(order, isNotNull);
    expect(order!.customerName, 'Ali');
    expect(order.customerPhone, '03001234567');
  });

  test('creates an order without a registered customer', () async {
    final productId = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Wheat',
        priceInPaisa: 140000,
        pricingQuantityGrams: 10000,
      ),
    );

    final orderId = await database.createOrder(
      items: [OrderItemInput(productId: productId, quantityGrams: 20000)],
    );

    final order = await database.getOrderById(orderId);

    expect(order, isNotNull);
    expect(order!.customerId, isNull);
    expect(order.customerName, isNull);
    expect(order.customerPhone, isNull);
    expect(order.totalInPaisa, 280000);
  });

  // ------------------------------------
  // PROCESSING TESTS
  // ------------------------------------

  test('updates processing status correctly', () async {
    final orderId = await _createTestOrder(database);

    await database.updateProcessingStatus(orderId, 'Processing');

    var order = await database.getOrderById(orderId);
    expect(order!.processingStatus, 'Processing');

    await database.updateProcessingStatus(orderId, 'Ready');

    order = await database.getOrderById(orderId);
    expect(order!.processingStatus, 'Ready');
  });

  test('rejects an invalid processing status', () async {
    final orderId = await _createTestOrder(database);

    await expectLater(
      database.updateProcessingStatus(orderId, 'Delivered'),
      throwsArgumentError,
    );
  });

  // ------------------------------------
  // DELIVERY TESTS
  // ------------------------------------

  test('records complete flour delivery', () async {
    final orderId = await _createTestOrder(database);

    // Move the order through the processing workflow.
    await database.updateProcessingStatus(orderId, 'Processing');
    await database.updateProcessingStatus(orderId, 'Ready');

    // Customer brought 25 kg grain.
    // The returned flour weighs 23 kg.
    await database.deliverOrder(
      orderId: orderId,
      deliveredFlourWeightGrams: 23000,
    );

    final order = await database.getOrderById(orderId);

    expect(order, isNotNull);
    expect(order!.processingStatus, 'Delivered');
    expect(order.deliveredFlourWeightGrams, 23000);
    expect(order.deliveredAt, isNotNull);

    // Processing charges remain based on the original 25 kg.
    expect(order.totalInPaisa, 350000);
  });

  test('does not allow a second flour delivery', () async {
    final orderId = await _createTestOrder(database);

    await database.updateProcessingStatus(orderId, 'Processing');
    await database.updateProcessingStatus(orderId, 'Ready');

    await database.deliverOrder(
      orderId: orderId,
      deliveredFlourWeightGrams: 23000,
    );

    await expectLater(
      database.deliverOrder(orderId: orderId, deliveredFlourWeightGrams: 22000),
      throwsStateError,
    );
  });

  test('does not allow zero or negative flour weight', () async {
    final orderId = await _createTestOrder(database);

    await expectLater(
      database.deliverOrder(orderId: orderId, deliveredFlourWeightGrams: 0),
      throwsArgumentError,
    );

    await expectLater(
      database.deliverOrder(orderId: orderId, deliveredFlourWeightGrams: -1000),
      throwsArgumentError,
    );
  });

  test('does not allow processing updates after delivery', () async {
    final orderId = await _createTestOrder(database);

    await database.updateProcessingStatus(orderId, 'Processing');
    await database.updateProcessingStatus(orderId, 'Ready');

    await database.deliverOrder(
      orderId: orderId,
      deliveredFlourWeightGrams: 23000,
    );

    await expectLater(
      database.updateProcessingStatus(orderId, 'Processing'),
      throwsStateError,
    );
  });

  // ------------------------------------
  // PAYMENT TESTS
  // ------------------------------------

  test('new order initially has unpaid status', () async {
    final orderId = await _createTestOrder(database);

    expect(await database.getTotalPaidInPaisa(orderId), 0);
    expect(await database.getOutstandingBalanceInPaisa(orderId), 350000);
    expect(await database.getPaymentStatus(orderId), 'Unpaid');
  });

  test('records a single payment correctly', () async {
    final orderId = await _createTestOrder(database);

    await database.addPayment(
      orderId: orderId,
      amountInPaisa: 100000,
      note: 'First payment',
    );

    expect(await database.getTotalPaidInPaisa(orderId), 100000);
    expect(await database.getOutstandingBalanceInPaisa(orderId), 250000);
    expect(await database.getPaymentStatus(orderId), 'Partially Paid');

    final payments = await database.getPaymentsForOrder(orderId);

    expect(payments.length, 1);
    expect(payments.first.amountInPaisa, 100000);
    expect(payments.first.note, 'First payment');
  });

  test('supports multiple installment payments', () async {
    final orderId = await _createTestOrder(database);

    await database.addPayment(orderId: orderId, amountInPaisa: 100000);
    await database.addPayment(orderId: orderId, amountInPaisa: 150000);
    await database.addPayment(orderId: orderId, amountInPaisa: 100000);

    expect(await database.getTotalPaidInPaisa(orderId), 350000);
    expect(await database.getOutstandingBalanceInPaisa(orderId), 0);
    expect(await database.getPaymentStatus(orderId), 'Paid');

    final payments = await database.getPaymentsForOrder(orderId);
    expect(payments.length, 3);
  });

  test('rejects payment greater than outstanding balance', () async {
    final orderId = await _createTestOrder(database);

    await database.addPayment(orderId: orderId, amountInPaisa: 300000);

    await expectLater(
      database.addPayment(orderId: orderId, amountInPaisa: 60000),
      throwsArgumentError,
    );

    expect(await database.getTotalPaidInPaisa(orderId), 300000);
    expect(await database.getOutstandingBalanceInPaisa(orderId), 50000);
  });

  test('rejects zero and negative payments', () async {
    final orderId = await _createTestOrder(database);

    await expectLater(
      database.addPayment(orderId: orderId, amountInPaisa: 0),
      throwsArgumentError,
    );

    await expectLater(
      database.addPayment(orderId: orderId, amountInPaisa: -1000),
      throwsArgumentError,
    );
  });

  test('does not accept payments after an order is fully paid', () async {
    final orderId = await _createTestOrder(database);

    await database.addPayment(orderId: orderId, amountInPaisa: 350000);

    await expectLater(
      database.addPayment(orderId: orderId, amountInPaisa: 100),
      throwsStateError,
    );
  });

  test('calculates outstanding balance across customer orders', () async {
    final customerId = await database.addCustomer(
      CustomersCompanion.insert(name: 'Ali'),
    );

    final productId = await database.addProduct(
      ProductsCompanion.insert(
        name: 'Wheat',
        priceInPaisa: 140000,
        pricingQuantityGrams: 10000,
      ),
    );

    final firstOrderId = await database.createOrder(
      customerId: customerId,
      items: [OrderItemInput(productId: productId, quantityGrams: 10000)],
    );

    final secondOrderId = await database.createOrder(
      customerId: customerId,
      items: [OrderItemInput(productId: productId, quantityGrams: 20000)],
    );

    // First order: Rs. 1,400. Pay Rs. 400.
    await database.addPayment(orderId: firstOrderId, amountInPaisa: 40000);

    // Second order: Rs. 2,800. Pay Rs. 800.
    await database.addPayment(orderId: secondOrderId, amountInPaisa: 80000);

    // Outstanding: Rs. 1,000 + Rs. 2,000 = Rs. 3,000.
    expect(
      await database.getCustomerOutstandingBalanceInPaisa(customerId),
      300000,
    );
  });
}

// ------------------------------------
// TEST HELPER
// ------------------------------------

Future<int> _createTestOrder(AppDatabase database) async {
  final productId = await database.addProduct(
    ProductsCompanion.insert(
      name: 'Wheat',
      priceInPaisa: 140000,
      pricingQuantityGrams: 10000,
    ),
  );

  return database.createOrder(
    items: [OrderItemInput(productId: productId, quantityGrams: 25000)],
  );
}
