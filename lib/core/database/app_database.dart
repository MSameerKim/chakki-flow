import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../features/orders/models/order_item_input.dart';

part 'app_database.g.dart';

// PRODUCTS TABLE

class Products extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get name => text()();

  // Money is stored in paisa.
  IntColumn get priceInPaisa => integer()();

  // Pricing basis is stored in grams.
  IntColumn get pricingQuantityGrams => integer()();

  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

// CUSTOMERS TABLE

class Customers extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get name => text()();

  TextColumn get phoneNumber => text().nullable()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

// ORDERS TABLE

class Orders extends Table {
  IntColumn get id => integer().autoIncrement()();

  // Every invoice number must be unique.
  TextColumn get invoiceNumber => text().unique()();

  // Customer is optional for walk-in orders.
  IntColumn get customerId => integer().nullable().references(
    Customers,
    #id,
    onDelete: KeyAction.setNull,
  )();

  // Historical customer information.
  TextColumn get customerName => text().nullable()();

  TextColumn get customerPhone => text().nullable()();

  // Additional charges for the order.
  IntColumn get additionalChargesInPaisa =>
      integer().withDefault(const Constant(0))();

  // Total processing charges, including additional charges.
  IntColumn get totalInPaisa => integer()();

  // Processing workflow: Received, Processing, Ready, or Delivered.
  TextColumn get processingStatus =>
      text().withDefault(const Constant('Received'))();

  // Actual flour weight returned to the customer.
  // This does not affect processing charges.
  IntColumn get deliveredFlourWeightGrams => integer().nullable()();

  // Null means flour has not yet been delivered.
  DateTimeColumn get deliveredAt => dateTime().nullable()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

// ORDER ITEMS TABLE

class OrderItems extends Table {
  IntColumn get id => integer().autoIncrement()();

  // If an order is deleted, its items are deleted too.
  IntColumn get orderId =>
      integer().references(Orders, #id, onDelete: KeyAction.cascade)();

  // Original product reference; history survives product deletion.
  IntColumn get productId => integer().nullable().references(
    Products,
    #id,
    onDelete: KeyAction.setNull,
  )();

  // Historical grain/product information.
  TextColumn get productName => text()();

  // Historical processing rate.
  IntColumn get priceInPaisa => integer()();

  IntColumn get pricingQuantityGrams => integer()();

  // Grain weight received from the customer.
  IntColumn get quantityGrams => integer()();

  // Saved processing charge for this grain item.
  IntColumn get lineTotalInPaisa => integer()();
}

// PAYMENTS TABLE

class Payments extends Table {
  IntColumn get id => integer().autoIncrement()();

  // Every payment belongs to an order.
  IntColumn get orderId =>
      integer().references(Orders, #id, onDelete: KeyAction.cascade)();

  // Payment amount stored in paisa.
  IntColumn get amountInPaisa => integer()();

  // Date and time when the customer paid.
  DateTimeColumn get paidAt => dateTime().withDefault(currentDateAndTime)();

  // Optional payment note.
  TextColumn get note => text().nullable()();
}

// DATABASE

@DriftDatabase(tables: [Products, Customers, Orders, OrderItems, Payments])
class AppDatabase extends _$AppDatabase {
  AppDatabase()
    : super(
        driftDatabase(
          name: 'chakki_flow',
          web: DriftWebOptions(
            sqlite3Wasm: Uri.parse('sqlite3.wasm'),
            driftWorker: Uri.parse('drift_worker.js'),
          ),
        ),
      );

  // Testing constructor.
  AppDatabase.forTesting(super.executor);

  // ------------------------------------
  // PRODUCT METHODS
  // ------------------------------------

  // CREATE
  Future<int> addProduct(ProductsCompanion product) {
    return into(products).insert(product);
  }

  // READ: Active products.
  Future<List<Product>> getActiveProducts() {
    return (select(products)
          ..where((table) => table.isActive.equals(true))
          ..orderBy([(table) => OrderingTerm.asc(table.name)]))
        .get();
  }

  // READ: All products.
  Future<List<Product>> getAllProducts() {
    return select(products).get();
  }

  // UPDATE
  Future<bool> updateProduct(int id, ProductsCompanion product) async {
    final updatedRows = await (update(
      products,
    )..where((table) => table.id.equals(id))).write(product);

    return updatedRows > 0;
  }

  // DEACTIVATE
  Future<bool> deactivateProduct(int id) async {
    final updatedRows =
        await (update(products)..where((table) => table.id.equals(id))).write(
          const ProductsCompanion(isActive: Value(false)),
        );

    return updatedRows > 0;
  }

  // ACTIVATE
  Future<bool> activateProduct(int id) async {
    final updatedRows =
        await (update(products)..where((table) => table.id.equals(id))).write(
          const ProductsCompanion(isActive: Value(true)),
        );

    return updatedRows > 0;
  }

  // CHECK DUPLICATE PRODUCT NAMES
  Future<bool> productNameExists(String name, {int? excludingId}) async {
    final normalizedName = name.trim().toLowerCase();

    final existingProducts = await select(products).get();

    return existingProducts.any(
      (product) =>
          product.id != excludingId &&
          product.name.trim().toLowerCase() == normalizedName,
    );
  }

  // ------------------------------------
  // CUSTOMER METHODS
  // ------------------------------------

  // CREATE
  Future<int> addCustomer(CustomersCompanion customer) {
    return into(customers).insert(customer);
  }

  // READ: Get all customers alphabetically.
  Future<List<Customer>> getAllCustomers() {
    return (select(
      customers,
    )..orderBy([(table) => OrderingTerm.asc(table.name)])).get();
  }

  // SEARCH: Search by customer name or phone.
  Future<List<Customer>> searchCustomers(String query) async {
    final normalizedQuery = query.trim().toLowerCase();

    final allCustomers = await getAllCustomers();

    if (normalizedQuery.isEmpty) {
      return allCustomers;
    }

    return allCustomers.where((customer) {
      final nameMatches = customer.name.toLowerCase().contains(normalizedQuery);

      final phoneMatches =
          customer.phoneNumber?.toLowerCase().contains(normalizedQuery) ??
          false;

      return nameMatches || phoneMatches;
    }).toList();
  }

  // UPDATE
  Future<bool> updateCustomer(int id, CustomersCompanion customer) async {
    final updatedRows = await (update(
      customers,
    )..where((table) => table.id.equals(id))).write(customer);

    return updatedRows > 0;
  }

  // DELETE
  // Order customer snapshots remain even if the customer is deleted.
  Future<bool> deleteCustomer(int id) async {
    final deletedRows = await (delete(
      customers,
    )..where((table) => table.id.equals(id))).go();

    return deletedRows > 0;
  }

  // ------------------------------------
  // ORDER METHODS
  // ------------------------------------

  // CREATE: Save an order and all its grain intake items atomically.
  Future<int> createOrder({
    int? customerId,
    required List<OrderItemInput> items,
    int additionalChargesInPaisa = 0,
  }) async {
    if (items.isEmpty) {
      throw ArgumentError('An order must contain at least one item.');
    }

    if (additionalChargesInPaisa < 0) {
      throw ArgumentError('Additional charges cannot be negative.');
    }

    return transaction(() async {
      String? savedCustomerName;
      String? savedCustomerPhone;

      // Verify and snapshot the optional customer.
      if (customerId != null) {
        final customer = await (select(
          customers,
        )..where((table) => table.id.equals(customerId))).getSingleOrNull();

        if (customer == null) {
          throw StateError('Selected customer does not exist.');
        }

        savedCustomerName = customer.name;
        savedCustomerPhone = customer.phoneNumber;
      }

      // Prepare historical grain and pricing information.
      final preparedItems =
          <
            ({
              int productId,
              String productName,
              int priceInPaisa,
              int pricingQuantityGrams,
              int quantityGrams,
              int lineTotalInPaisa,
            })
          >[];

      var subtotalInPaisa = 0;

      for (final item in items) {
        if (item.quantityGrams <= 0) {
          throw ArgumentError(
            'Received grain weight must be greater than zero.',
          );
        }

        // Only active grain types can be selected.
        final product =
            await (select(products)
                  ..where((table) => table.id.equals(item.productId))
                  ..where((table) => table.isActive.equals(true)))
                .getSingleOrNull();

        if (product == null) {
          throw StateError(
            'Product ${item.productId} does not exist or is inactive.',
          );
        }

        if (product.priceInPaisa <= 0 || product.pricingQuantityGrams <= 0) {
          throw StateError('Product pricing information is invalid.');
        }

        // Processing charges are calculated from grain received.
        final lineTotal =
            (product.priceInPaisa *
                    item.quantityGrams /
                    product.pricingQuantityGrams)
                .round();

        subtotalInPaisa += lineTotal;

        preparedItems.add((
          productId: product.id,
          productName: product.name,
          priceInPaisa: product.priceInPaisa,
          pricingQuantityGrams: product.pricingQuantityGrams,
          quantityGrams: item.quantityGrams,
          lineTotalInPaisa: lineTotal,
        ));
      }

      final totalInPaisa = subtotalInPaisa + additionalChargesInPaisa;

      // Generate a unique invoice number.
      final now = DateTime.now();

      final invoiceNumber =
          'CF-${now.year}'
          '${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}-'
          '${now.microsecondsSinceEpoch}';

      // Insert the order first.
      final orderId = await into(orders).insert(
        OrdersCompanion.insert(
          invoiceNumber: invoiceNumber,
          customerId: Value(customerId),
          customerName: Value(savedCustomerName),
          customerPhone: Value(savedCustomerPhone),
          additionalChargesInPaisa: Value(additionalChargesInPaisa),
          totalInPaisa: totalInPaisa,
        ),
      );

      // Insert all grain intake items.
      for (final item in preparedItems) {
        await into(orderItems).insert(
          OrderItemsCompanion.insert(
            orderId: orderId,
            productId: Value(item.productId),
            productName: item.productName,
            priceInPaisa: item.priceInPaisa,
            pricingQuantityGrams: item.pricingQuantityGrams,
            quantityGrams: item.quantityGrams,
            lineTotalInPaisa: item.lineTotalInPaisa,
          ),
        );
      }

      return orderId;
    });
  }

  // READ: Retrieve all orders, newest first.
  Future<List<Order>> getAllOrders() {
    return (select(
      orders,
    )..orderBy([(table) => OrderingTerm.desc(table.createdAt)])).get();
  }

  // READ: Retrieve one order by ID.
  Future<Order?> getOrderById(int id) {
    return (select(
      orders,
    )..where((table) => table.id.equals(id))).getSingleOrNull();
  }

  // READ: Retrieve all items belonging to an order.
  Future<List<OrderItem>> getOrderItems(int orderId) {
    return (select(
      orderItems,
    )..where((table) => table.orderId.equals(orderId))).get();
  }

  // READ: Retrieve one order by invoice number.
  Future<Order?> getOrderByInvoiceNumber(String invoiceNumber) {
    return (select(orders)
          ..where((table) => table.invoiceNumber.equals(invoiceNumber)))
        .getSingleOrNull();
  }

  // UPDATE: Edit an existing order while preserving its invoice and date.
  Future<bool> updateOrder({
    required int orderId,
    int? customerId,
    required List<OrderItemInput> items,
    int additionalChargesInPaisa = 0,
  }) async {
    if (items.isEmpty) {
      throw ArgumentError('An order must contain at least one item.');
    }

    if (additionalChargesInPaisa < 0) {
      throw ArgumentError('Additional charges cannot be negative.');
    }

    return transaction(() async {
      final existingOrder = await getOrderById(orderId);

      if (existingOrder == null) {
        throw StateError('Order does not exist.');
      }

      if (existingOrder.deliveredAt != null ||
          existingOrder.processingStatus == 'Delivered') {
        throw StateError('A delivered order cannot be edited.');
      }

      String? savedCustomerName;
      String? savedCustomerPhone;

      if (customerId != null) {
        final customer = await (select(
          customers,
        )..where((table) => table.id.equals(customerId))).getSingleOrNull();

        if (customer == null) {
          throw StateError('Selected customer does not exist.');
        }

        savedCustomerName = customer.name;
        savedCustomerPhone = customer.phoneNumber;
      }

      final oldItems = await getOrderItems(orderId);

      var subtotalInPaisa = 0;

      final preparedItems =
          <
            ({
              int productId,
              String productName,
              int priceInPaisa,
              int pricingQuantityGrams,
              int quantityGrams,
              int lineTotalInPaisa,
            })
          >[];

      for (final item in items) {
        if (item.quantityGrams <= 0) {
          throw ArgumentError(
            'Received grain weight must be greater than zero.',
          );
        }

        final product = await (select(
          products,
        )..where((table) => table.id.equals(item.productId))).getSingleOrNull();

        if (product == null) {
          throw StateError('Selected product does not exist.');
        }

        // An existing item keeps its historical rate.
        // A newly selected product must be active and uses its current rate.
        final previousItems = oldItems.where(
          (oldItem) => oldItem.productId == item.productId,
        );

        final previousItem = previousItems.isEmpty ? null : previousItems.first;

        if (previousItem == null && !product.isActive) {
          throw StateError('A newly selected product must be active.');
        }

        final priceInPaisa = previousItem?.priceInPaisa ?? product.priceInPaisa;

        final pricingQuantityGrams =
            previousItem?.pricingQuantityGrams ?? product.pricingQuantityGrams;

        if (priceInPaisa <= 0 || pricingQuantityGrams <= 0) {
          throw StateError('Product pricing information is invalid.');
        }

        final lineTotal =
            (priceInPaisa * item.quantityGrams / pricingQuantityGrams).round();

        subtotalInPaisa += lineTotal;

        preparedItems.add((
          productId: product.id,
          productName: previousItem?.productName ?? product.name,
          priceInPaisa: priceInPaisa,
          pricingQuantityGrams: pricingQuantityGrams,
          quantityGrams: item.quantityGrams,
          lineTotalInPaisa: lineTotal,
        ));
      }

      final newTotalInPaisa = subtotalInPaisa + additionalChargesInPaisa;

      final totalPaid = await getTotalPaidInPaisa(orderId);

      if (newTotalInPaisa < totalPaid) {
        throw StateError(
          'The new order total cannot be less than the amount already paid.',
        );
      }

      await (update(orders)..where((table) => table.id.equals(orderId))).write(
        OrdersCompanion(
          customerId: Value(customerId),
          customerName: Value(savedCustomerName),
          customerPhone: Value(savedCustomerPhone),
          additionalChargesInPaisa: Value(additionalChargesInPaisa),
          totalInPaisa: Value(newTotalInPaisa),
        ),
      );

      await (delete(
        orderItems,
      )..where((table) => table.orderId.equals(orderId))).go();

      for (final item in preparedItems) {
        await into(orderItems).insert(
          OrderItemsCompanion.insert(
            orderId: orderId,
            productId: Value(item.productId),
            productName: item.productName,
            priceInPaisa: item.priceInPaisa,
            pricingQuantityGrams: item.pricingQuantityGrams,
            quantityGrams: item.quantityGrams,
            lineTotalInPaisa: item.lineTotalInPaisa,
          ),
        );
      }

      return true;
    });
  }

  // DELETE: Only allow deletion when no payments have been recorded.
  Future<bool> deleteOrder(int orderId) async {
    return transaction(() async {
      final order = await getOrderById(orderId);

      if (order == null) {
        throw StateError('Order does not exist.');
      }

      final existingPayments = await getPaymentsForOrder(orderId);

      if (existingPayments.isNotEmpty) {
        throw StateError(
          'This order has payment records and cannot be deleted.',
        );
      }

      final deletedRows = await (delete(
        orders,
      )..where((table) => table.id.equals(orderId))).go();

      return deletedRows > 0;
    });
  }

  // ------------------------------------
  // PROCESSING AND DELIVERY METHODS
  // ------------------------------------

  // Update processing status.
  // Delivered orders cannot be changed.
  Future<bool> updateProcessingStatus(int orderId, String status) async {
    const allowedStatuses = ['Received', 'Processing', 'Ready'];

    if (!allowedStatuses.contains(status)) {
      throw ArgumentError('Invalid processing status.');
    }

    final order = await getOrderById(orderId);

    if (order == null) {
      throw StateError('Order does not exist.');
    }

    if (order.deliveredAt != null || order.processingStatus == 'Delivered') {
      throw StateError('This order has already been delivered.');
    }

    final updatedRows =
        await (update(orders)..where((table) => table.id.equals(orderId)))
            .write(OrdersCompanion(processingStatus: Value(status)));

    return updatedRows > 0;
  }

  // Record the complete flour delivery exactly once.
  // Only orders marked Ready can be delivered.
  Future<bool> deliverOrder({
    required int orderId,
    required int deliveredFlourWeightGrams,
    DateTime? deliveredAt,
  }) async {
    if (deliveredFlourWeightGrams <= 0) {
      throw ArgumentError('Delivered flour weight must be greater than zero.');
    }

    return transaction(() async {
      final order = await getOrderById(orderId);

      if (order == null) {
        throw StateError('Order does not exist.');
      }

      if (order.deliveredAt != null || order.processingStatus == 'Delivered') {
        throw StateError('This order has already been delivered.');
      }

      if (order.processingStatus != 'Ready') {
        throw StateError('Only Ready orders can be delivered.');
      }

      final updatedRows =
          await (update(
            orders,
          )..where((table) => table.id.equals(orderId))).write(
            OrdersCompanion(
              // Delivery means flour has actually been handed over.
              processingStatus: const Value('Delivered'),
              deliveredFlourWeightGrams: Value(deliveredFlourWeightGrams),
              deliveredAt: Value(deliveredAt ?? DateTime.now()),
            ),
          );

      return updatedRows > 0;
    });
  }

  // ------------------------------------
  // PAYMENT METHODS
  // ------------------------------------

  // Record a payment against an order.
  Future<int> addPayment({
    required int orderId,
    required int amountInPaisa,
    DateTime? paidAt,
    String? note,
  }) async {
    if (amountInPaisa <= 0) {
      throw ArgumentError('Payment amount must be greater than zero.');
    }

    return transaction(() async {
      final order = await getOrderById(orderId);

      if (order == null) {
        throw StateError('Order does not exist.');
      }

      final paidSoFar = await getTotalPaidInPaisa(orderId);
      final outstanding = order.totalInPaisa - paidSoFar;

      if (outstanding <= 0) {
        throw StateError('This order has already been fully paid.');
      }

      if (amountInPaisa > outstanding) {
        throw ArgumentError('Payment cannot exceed the outstanding balance.');
      }

      return into(payments).insert(
        PaymentsCompanion.insert(
          orderId: orderId,
          amountInPaisa: amountInPaisa,
          paidAt: Value(paidAt ?? DateTime.now()),
          note: Value(note),
        ),
      );
    });
  }

  // Retrieve all payments for one order, oldest first.
  Future<List<Payment>> getPaymentsForOrder(int orderId) {
    return (select(payments)
          ..where((table) => table.orderId.equals(orderId))
          ..orderBy([(table) => OrderingTerm.asc(table.paidAt)]))
        .get();
  }

  // Calculate total paid against one order.
  Future<int> getTotalPaidInPaisa(int orderId) async {
    final total = payments.amountInPaisa.sum();

    final query = selectOnly(payments)
      ..addColumns([total])
      ..where(payments.orderId.equals(orderId));

    final result = await query.getSingle();

    return result.read(total) ?? 0;
  }

  // Calculate outstanding balance for one order.
  Future<int> getOutstandingBalanceInPaisa(int orderId) async {
    final order = await getOrderById(orderId);

    if (order == null) {
      throw StateError('Order does not exist.');
    }

    final paid = await getTotalPaidInPaisa(orderId);
    final outstanding = order.totalInPaisa - paid;

    return outstanding < 0 ? 0 : outstanding;
  }

  // Payment status: Unpaid, Partially Paid, or Paid.
  Future<String> getPaymentStatus(int orderId) async {
    final order = await getOrderById(orderId);

    if (order == null) {
      throw StateError('Order does not exist.');
    }

    final paid = await getTotalPaidInPaisa(orderId);

    if (paid <= 0) {
      return 'Unpaid';
    }

    if (paid < order.totalInPaisa) {
      return 'Partially Paid';
    }

    return 'Paid';
  }

  // Calculate a customer's total outstanding balance.
  Future<int> getCustomerOutstandingBalanceInPaisa(int customerId) async {
    final customerOrders = await (select(
      orders,
    )..where((table) => table.customerId.equals(customerId))).get();

    var totalOutstanding = 0;

    for (final order in customerOrders) {
      final outstanding = await getOutstandingBalanceInPaisa(order.id);
      totalOutstanding += outstanding;
    }

    return totalOutstanding;
  }

  // ------------------------------------
  // DATABASE MIGRATION
  // ------------------------------------

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(customers);
      }

      if (from < 3) {
        await m.createTable(orders);
        await m.createTable(orderItems);
      }

      if (from < 4) {
        await m.addColumn(orders, orders.processingStatus);
        await m.addColumn(orders, orders.deliveredFlourWeightGrams);
        await m.addColumn(orders, orders.deliveredAt);

        await m.createTable(payments);
      }
    },
  );
}
