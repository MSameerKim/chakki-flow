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

  // One combined additional charge per order.
  IntColumn get additionalChargesInPaisa =>
      integer().withDefault(const Constant(0))();

  // Final total, including additional charges.
  IntColumn get totalInPaisa => integer()();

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

  // Historical product information.
  TextColumn get productName => text()();

  IntColumn get priceInPaisa => integer()();

  IntColumn get pricingQuantityGrams => integer()();

  IntColumn get quantityGrams => integer()();

  // Saved line total for this product.
  IntColumn get lineTotalInPaisa => integer()();
}

// DATABASE

@DriftDatabase(tables: [Products, Customers, Orders, OrderItems])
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

  // CREATE: Save an order and all its items atomically.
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

      // Prepare historical product information.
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
          throw ArgumentError('Product quantity must be greater than zero.');
        }

        // Only active products can be sold.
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

        // Calculate the line total using the current product price.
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

      // Calculate the complete bill.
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

      // Insert all order items using the actual order ID.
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

  // ------------------------------------
  // DATABASE MIGRATION
  // ------------------------------------

  @override
  int get schemaVersion => 3;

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
    },
  );
}
