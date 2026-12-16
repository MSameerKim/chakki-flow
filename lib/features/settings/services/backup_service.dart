import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';

class BackupService {
  static const String _appIdentifier = 'ChakkiFlow';
  static const int _backupFormatVersion = 1;
  static const int _schemaVersion = 4;

  // ============================================================
  // EXPORT BACKUP
  // ============================================================

  static Future<String> createBackup(AppDatabase database) async {
    final products = await database.select(database.products).get();
    final customers = await database.select(database.customers).get();
    final orders = await database.select(database.orders).get();
    final orderItems = await database.select(database.orderItems).get();
    final payments = await database.select(database.payments).get();

    final backup = {
      'appIdentifier': _appIdentifier,
      'backupFormatVersion': _backupFormatVersion,
      'schemaVersion': _schemaVersion,
      'createdAt': DateTime.now().toIso8601String(),

      'products': products.map((item) {
        return {
          'id': item.id,
          'name': item.name,
          'priceInPaisa': item.priceInPaisa,
          'pricingQuantityGrams': item.pricingQuantityGrams,
          'isActive': item.isActive,
          'createdAt': item.createdAt.toIso8601String(),
        };
      }).toList(),

      'customers': customers.map((item) {
        return {
          'id': item.id,
          'name': item.name,
          'phoneNumber': item.phoneNumber,
          'createdAt': item.createdAt.toIso8601String(),
        };
      }).toList(),

      'orders': orders.map((item) {
        return {
          'id': item.id,
          'invoiceNumber': item.invoiceNumber,
          'customerId': item.customerId,
          'customerName': item.customerName,
          'customerPhone': item.customerPhone,
          'additionalChargesInPaisa': item.additionalChargesInPaisa,
          'totalInPaisa': item.totalInPaisa,
          'processingStatus': item.processingStatus,
          'deliveredFlourWeightGrams': item.deliveredFlourWeightGrams,
          'deliveredAt': item.deliveredAt?.toIso8601String(),
          'createdAt': item.createdAt.toIso8601String(),
        };
      }).toList(),

      'orderItems': orderItems.map((item) {
        return {
          'id': item.id,
          'orderId': item.orderId,
          'productId': item.productId,
          'productName': item.productName,
          'priceInPaisa': item.priceInPaisa,
          'pricingQuantityGrams': item.pricingQuantityGrams,
          'quantityGrams': item.quantityGrams,
          'lineTotalInPaisa': item.lineTotalInPaisa,
        };
      }).toList(),

      'payments': payments.map((item) {
        return {
          'id': item.id,
          'orderId': item.orderId,
          'amountInPaisa': item.amountInPaisa,
          'paidAt': item.paidAt.toIso8601String(),
          'note': item.note,
        };
      }).toList(),
    };

    return const JsonEncoder.withIndent('  ').convert(backup);
  }

  // ============================================================
  // RESTORE BACKUP
  // ============================================================

  static Future<void> restoreBackup(
    AppDatabase database,
    String jsonContent,
  ) async {
    final dynamic decoded;

    try {
      decoded = jsonDecode(jsonContent);
    } catch (_) {
      throw const FormatException('The selected file is not valid JSON.');
    }

    if (decoded is! Map) {
      throw const FormatException('Invalid backup file structure.');
    }

    final backup = Map<String, dynamic>.from(decoded);

    if (backup['appIdentifier'] != _appIdentifier) {
      throw const FormatException('This file is not a ChakkiFlow backup.');
    }

    if (backup['backupFormatVersion'] != _backupFormatVersion) {
      throw const FormatException('Unsupported backup format version.');
    }

    if (backup['schemaVersion'] != _schemaVersion) {
      throw const FormatException(
        'This backup is not compatible with the current database version.',
      );
    }

    _parseDate(backup['createdAt'], 'createdAt');

    // Parse and validate every record before touching the database.
    final productRows = _readRows(backup, 'products');
    final customerRows = _readRows(backup, 'customers');
    final orderRows = _readRows(backup, 'orders');
    final orderItemRows = _readRows(backup, 'orderItems');
    final paymentRows = _readRows(backup, 'payments');

    final productCompanions = productRows.map((row) {
      return ProductsCompanion(
        id: Value(_requiredInt(row, 'id')),
        name: Value(_requiredString(row, 'name')),
        priceInPaisa: Value(_requiredInt(row, 'priceInPaisa')),
        pricingQuantityGrams: Value(_requiredInt(row, 'pricingQuantityGrams')),
        isActive: Value(_requiredBool(row, 'isActive')),
        createdAt: Value(_requiredDate(row, 'createdAt')),
      );
    }).toList();

    final customerCompanions = customerRows.map((row) {
      return CustomersCompanion(
        id: Value(_requiredInt(row, 'id')),
        name: Value(_requiredString(row, 'name')),
        phoneNumber: Value(_nullableString(row, 'phoneNumber')),
        createdAt: Value(_requiredDate(row, 'createdAt')),
      );
    }).toList();

    final orderCompanions = orderRows.map((row) {
      return OrdersCompanion(
        id: Value(_requiredInt(row, 'id')),
        invoiceNumber: Value(_requiredString(row, 'invoiceNumber')),
        customerId: Value(_nullableInt(row, 'customerId')),
        customerName: Value(_nullableString(row, 'customerName')),
        customerPhone: Value(_nullableString(row, 'customerPhone')),
        additionalChargesInPaisa: Value(
          _requiredInt(row, 'additionalChargesInPaisa'),
        ),
        totalInPaisa: Value(_requiredInt(row, 'totalInPaisa')),
        processingStatus: Value(_requiredString(row, 'processingStatus')),
        deliveredFlourWeightGrams: Value(
          _nullableInt(row, 'deliveredFlourWeightGrams'),
        ),
        deliveredAt: Value(_nullableDate(row, 'deliveredAt')),
        createdAt: Value(_requiredDate(row, 'createdAt')),
      );
    }).toList();

    final orderItemCompanions = orderItemRows.map((row) {
      return OrderItemsCompanion(
        id: Value(_requiredInt(row, 'id')),
        orderId: Value(_requiredInt(row, 'orderId')),
        productId: Value(_nullableInt(row, 'productId')),
        productName: Value(_requiredString(row, 'productName')),
        priceInPaisa: Value(_requiredInt(row, 'priceInPaisa')),
        pricingQuantityGrams: Value(_requiredInt(row, 'pricingQuantityGrams')),
        quantityGrams: Value(_requiredInt(row, 'quantityGrams')),
        lineTotalInPaisa: Value(_requiredInt(row, 'lineTotalInPaisa')),
      );
    }).toList();

    final paymentCompanions = paymentRows.map((row) {
      return PaymentsCompanion(
        id: Value(_requiredInt(row, 'id')),
        orderId: Value(_requiredInt(row, 'orderId')),
        amountInPaisa: Value(_requiredInt(row, 'amountInPaisa')),
        paidAt: Value(_requiredDate(row, 'paidAt')),
        note: Value(_nullableString(row, 'note')),
      );
    }).toList();

    // Validate IDs, invoice numbers, statuses and relationships.
    _validateUniqueIds(productRows, 'products');
    _validateUniqueIds(customerRows, 'customers');
    _validateUniqueIds(orderRows, 'orders');
    _validateUniqueIds(orderItemRows, 'orderItems');
    _validateUniqueIds(paymentRows, 'payments');

    final productIds = _idSet(productRows);
    final customerIds = _idSet(customerRows);
    final orderIds = _idSet(orderRows);

    final invoiceNumbers = <String>{};

    for (final row in orderRows) {
      final invoice = _requiredString(row, 'invoiceNumber');

      if (!invoiceNumbers.add(invoice)) {
        throw const FormatException(
          'The backup contains duplicate invoice numbers.',
        );
      }

      final status = _requiredString(row, 'processingStatus');

      if (!['Received', 'Processing', 'Ready', 'Delivered'].contains(status)) {
        throw FormatException('Invalid order status: $status');
      }

      final customerId = _nullableInt(row, 'customerId');

      if (customerId != null && !customerIds.contains(customerId)) {
        throw const FormatException(
          'An order refers to a customer that does not exist in the backup.',
        );
      }
    }

    for (final row in orderItemRows) {
      if (!orderIds.contains(_requiredInt(row, 'orderId'))) {
        throw const FormatException(
          'An order item refers to an order that does not exist.',
        );
      }

      final productId = _nullableInt(row, 'productId');

      if (productId != null && !productIds.contains(productId)) {
        throw const FormatException(
          'An order item refers to a product that does not exist.',
        );
      }
    }

    for (final row in paymentRows) {
      if (!orderIds.contains(_requiredInt(row, 'orderId'))) {
        throw const FormatException(
          'A payment refers to an order that does not exist.',
        );
      }
    }

    // Replace the database atomically.
    await database.transaction(() async {
      await database.delete(database.payments).go();
      await database.delete(database.orderItems).go();
      await database.delete(database.orders).go();
      await database.delete(database.customers).go();
      await database.delete(database.products).go();

      for (final item in productCompanions) {
        await database.into(database.products).insert(item);
      }

      for (final item in customerCompanions) {
        await database.into(database.customers).insert(item);
      }

      for (final item in orderCompanions) {
        await database.into(database.orders).insert(item);
      }

      for (final item in orderItemCompanions) {
        await database.into(database.orderItems).insert(item);
      }

      for (final item in paymentCompanions) {
        await database.into(database.payments).insert(item);
      }
    });
  }

  // ============================================================
  // VALIDATION HELPERS
  // ============================================================

  static List<Map<String, dynamic>> _readRows(
    Map<String, dynamic> backup,
    String key,
  ) {
    final value = backup[key];

    if (value is! List) {
      throw FormatException('Missing or invalid "$key" section.');
    }

    return value.map((item) {
      if (item is! Map) {
        throw FormatException('Invalid record in "$key".');
      }

      return Map<String, dynamic>.from(item);
    }).toList();
  }

  static int _requiredInt(Map<String, dynamic> row, String key) {
    final value = row[key];

    if (value is! int) {
      throw FormatException('Invalid or missing "$key" value.');
    }

    return value;
  }

  static int? _nullableInt(Map<String, dynamic> row, String key) {
    final value = row[key];

    if (value == null) return null;

    if (value is! int) {
      throw FormatException('Invalid "$key" value.');
    }

    return value;
  }

  static String _requiredString(Map<String, dynamic> row, String key) {
    final value = row[key];

    if (value is! String) {
      throw FormatException('Invalid or missing "$key" value.');
    }

    return value;
  }

  static String? _nullableString(Map<String, dynamic> row, String key) {
    final value = row[key];

    if (value == null) return null;

    if (value is! String) {
      throw FormatException('Invalid "$key" value.');
    }

    return value;
  }

  static bool _requiredBool(Map<String, dynamic> row, String key) {
    final value = row[key];

    if (value is! bool) {
      throw FormatException('Invalid or missing "$key" value.');
    }

    return value;
  }

  static DateTime _parseDate(dynamic value, String key) {
    if (value is! String) {
      throw FormatException('Invalid or missing "$key" date.');
    }

    try {
      return DateTime.parse(value);
    } catch (_) {
      throw FormatException('Invalid "$key" date.');
    }
  }

  static DateTime _requiredDate(Map<String, dynamic> row, String key) {
    return _parseDate(row[key], key);
  }

  static DateTime? _nullableDate(Map<String, dynamic> row, String key) {
    final value = row[key];

    if (value == null) return null;

    return _parseDate(value, key);
  }

  static Set<int> _idSet(List<Map<String, dynamic>> rows) {
    return rows.map((row) => _requiredInt(row, 'id')).toSet();
  }

  static void _validateUniqueIds(
    List<Map<String, dynamic>> rows,
    String table,
  ) {
    final ids = <int>{};

    for (final row in rows) {
      final id = _requiredInt(row, 'id');

      if (id <= 0 || !ids.add(id)) {
        throw FormatException('Invalid or duplicate ID in "$table".');
      }
    }
  }
}
