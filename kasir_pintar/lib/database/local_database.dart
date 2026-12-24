import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../models/product.dart';
import '../models/transaction.dart';

/// SQLite local cache & offline transaction queue.
/// Never stores passwords, auth tokens, or secrets.
class LocalDatabase {
  LocalDatabase._();
  static final LocalDatabase instance = LocalDatabase._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dbDir = await getDatabasesPath();
    final path = p.join(dbDir, 'kasir_pintar_cache.db');

    return openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE cached_products (
            id TEXT PRIMARY KEY,
            store_id TEXT NOT NULL,
            product_name TEXT NOT NULL,
            barcode TEXT,
            category TEXT NOT NULL,
            purchase_price REAL NOT NULL,
            selling_price REAL NOT NULL,
            stock REAL NOT NULL,
            minimum_stock REAL NOT NULL,
            unit TEXT NOT NULL,
            sell_in_gram INTEGER NOT NULL DEFAULT 0,
            is_rental INTEGER NOT NULL DEFAULT 0,
            rental_period_unit TEXT,
            rental_require_phone INTEGER NOT NULL DEFAULT 0,
            discount_percentage REAL NOT NULL DEFAULT 0,
            discount_valid_until TEXT,
            image_url TEXT,
            is_active INTEGER NOT NULL DEFAULT 1,
            updated_at TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE cached_store (
            id TEXT PRIMARY KEY,
            payload TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE offline_transactions_queue (
            id TEXT PRIMARY KEY,
            store_id TEXT NOT NULL,
            transaction_number TEXT NOT NULL UNIQUE,
            payload TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'queued',
            retry_count INTEGER NOT NULL DEFAULT 0,
            last_error TEXT,
            created_at TEXT NOT NULL
          )
        ''');
      },
    );
  }

  Future<void> cacheProducts(String storeId, List<ProductModel> products) async {
    if (kIsWeb) return;
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'cached_products',
        where: 'store_id = ?',
        whereArgs: [storeId],
      );
      for (final prod in products) {
        await txn.insert(
          'cached_products',
          prod.toSqliteMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<ProductModel>> getCachedProducts(String storeId) async {
    if (kIsWeb) return [];
    final db = await database;
    final rows = await db.query(
      'cached_products',
      where: 'store_id = ? AND is_active = 1',
      whereArgs: [storeId],
      orderBy: 'product_name ASC',
    );
    return rows.map(ProductModel.fromJson).toList();
  }

  Future<void> updateCachedProductStock(String productId, double delta) async {
    if (kIsWeb) return;
    final db = await database;
    await db.rawUpdate(
      'UPDATE cached_products SET stock = MAX(0, stock + ?) WHERE id = ?',
      [delta, productId],
    );
  }

  Future<void> cacheStorePayload(String storeId, Map<String, dynamic> storeJson) async {
    if (kIsWeb) return;
    final db = await database;
    await db.insert(
      'cached_store',
      {
        'id': storeId,
        'payload': jsonEncode(storeJson),
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, dynamic>?> getCachedStorePayload(String storeId) async {
    if (kIsWeb) return null;
    final db = await database;
    final rows = await db.query(
      'cached_store',
      where: 'id = ?',
      whereArgs: [storeId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return jsonDecode(rows.first['payload'] as String) as Map<String, dynamic>;
  }

  Future<void> enqueueOfflineTransaction(TransactionModel tx) async {
    if (kIsWeb) return;
    final db = await database;
    await db.insert(
      'offline_transactions_queue',
      {
        'id': tx.id,
        'store_id': tx.storeId,
        'transaction_number': tx.transactionNumber,
        'payload': jsonEncode(tx.toJson()),
        'status': 'queued',
        'retry_count': 0,
        'last_error': null,
        'created_at': tx.createdAt.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<List<Map<String, dynamic>>> getQueuedTransactions(String storeId) async {
    if (kIsWeb) return [];
    final db = await database;
    return db.query(
      'offline_transactions_queue',
      where: "store_id = ? AND status IN ('queued', 'failed')",
      whereArgs: [storeId],
      orderBy: 'created_at ASC',
    );
  }

  Future<int> getPendingQueueCount(String storeId) async {
    if (kIsWeb) return 0;
    final db = await database;
    final res = await db.rawQuery(
      "SELECT COUNT(*) as cnt FROM offline_transactions_queue WHERE store_id = ? AND status IN ('queued', 'failed')",
      [storeId],
    );
    return Sqflite.firstIntValue(res) ?? 0;
  }

  Future<void> markQueueSynced(String id) async {
    if (kIsWeb) return;
    final db = await database;
    await db.delete(
      'offline_transactions_queue',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> markQueueFailed(String id, String error) async {
    if (kIsWeb) return;
    final db = await database;
    await db.rawUpdate(
      '''
      UPDATE offline_transactions_queue
      SET status = 'failed', retry_count = retry_count + 1, last_error = ?
      WHERE id = ?
      ''',
      [error, id],
    );
  }

  Future<void> clearAllCache() async {
    if (kIsWeb) return;
    final db = await database;
    await db.delete('cached_products');
    await db.delete('cached_store');
    await db.delete('offline_transactions_queue');
  }
}
