import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/agen.dart';
import '../models/item_transaksi.dart';
import '../models/produk.dart';
import '../models/transaksi.dart';

enum PeriodeFilter {
  harian('Harian'),
  mingguan('Mingguan'),
  bulanan('Bulanan'),
  tahunan('Tahunan');

  const PeriodeFilter(this.label);

  final String label;
}

class RentangTanggal {
  const RentangTanggal({required this.mulai, required this.selesai});

  /// Tanggal awal inklusif (dinormalisasi ke 00:00:00 waktu lokal).
  final DateTime mulai;

  /// Tanggal akhir inklusif (dinormalisasi ke 00:00:00 waktu lokal).
  final DateTime selesai;
}

class LocalDb {
  LocalDb._();

  static final LocalDb instance = LocalDb._();

  static const _dbName = 'bakule.db';
  static const _dbVersion = 1;
  static const _inClauseChunkSize = 500;

  static const _tableProduk = 'produk';
  static const _tableAgen = 'agen';
  static const _tableTransaksi = 'transaksi';
  static const _tableItemTransaksi = 'item_transaksi';

  Database? _database;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      return existing;
    }
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, _dbName);

    return openDatabase(
      dbPath,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_tableProduk (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nama_produk TEXT NOT NULL,
        harga_dasar INTEGER NOT NULL CHECK (harga_dasar >= 0)
      )
    ''');

    await db.execute('''
      CREATE TABLE $_tableAgen (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nama_agen TEXT NOT NULL,
        no_hp TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE $_tableTransaksi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        agen_id INTEGER,
        nama_agen TEXT NOT NULL,
        tanggal TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'BERJALAN'
          CHECK (status IN ('BERJALAN', 'SELESAI')),
        FOREIGN KEY (agen_id) REFERENCES $_tableAgen (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE $_tableItemTransaksi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        transaksi_id INTEGER NOT NULL,
        produk_id INTEGER,
        nama_produk TEXT NOT NULL,
        harga_dasar INTEGER NOT NULL CHECK (harga_dasar >= 0),
        qty_bawa INTEGER NOT NULL CHECK (qty_bawa > 0),
        qty_terjual INTEGER NOT NULL DEFAULT 0 CHECK (qty_terjual >= 0),
        qty_sisa_layak INTEGER NOT NULL DEFAULT 0 CHECK (qty_sisa_layak >= 0),
        qty_sisa_rusak INTEGER NOT NULL DEFAULT 0 CHECK (qty_sisa_rusak >= 0),
        FOREIGN KEY (transaksi_id) REFERENCES $_tableTransaksi (id) ON DELETE CASCADE,
        FOREIGN KEY (produk_id) REFERENCES $_tableProduk (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_transaksi_tanggal_status
      ON $_tableTransaksi (tanggal, status)
    ''');

    await db.execute('''
      CREATE INDEX idx_item_transaksi_transaksi_id
      ON $_tableItemTransaksi (transaksi_id)
    ''');
  }

  Future<void> close() async {
    final db = _database;
    if (db != null && db.isOpen) {
      await db.close();
    }
    _database = null;
  }

  // ---------------------------------------------------------------------------
  //                         Rentang Tanggal Helper
  // ---------------------------------------------------------------------------

  static RentangTanggal hitungRentangTanggal(
    PeriodeFilter periode, {
    DateTime? acuan,
  }) {
    final referensi = acuan ?? DateTime.now();
    final hari = DateTime(referensi.year, referensi.month, referensi.day);

    switch (periode) {
      case PeriodeFilter.harian:
        return RentangTanggal(mulai: hari, selesai: hari);
      case PeriodeFilter.mingguan:
        final offsetSenin = hari.weekday - DateTime.monday;
        final mulai = DateTime(hari.year, hari.month, hari.day - offsetSenin);
        final selesai = DateTime(mulai.year, mulai.month, mulai.day + 6);
        return RentangTanggal(mulai: mulai, selesai: selesai);
      case PeriodeFilter.bulanan:
        final mulai = DateTime(hari.year, hari.month, 1);
        final selesai = DateTime(hari.year, hari.month + 1, 0);
        return RentangTanggal(mulai: mulai, selesai: selesai);
      case PeriodeFilter.tahunan:
        final mulai = DateTime(hari.year, 1, 1);
        final selesai = DateTime(hari.year, 12, 31);
        return RentangTanggal(mulai: mulai, selesai: selesai);
    }
  }

  // ---------------------------------------------------------------------------
  // CRUD Produk
  // ---------------------------------------------------------------------------

  Future<int> insertProduk(Produk produk) async {
    if (produk.hargaDasar < 0) {
      throw ArgumentError('harga_dasar tidak boleh negatif.');
    }
    final db = await database;
    final data = produk.toMap()..remove('id');
    return db.insert(_tableProduk, data);
  }

  Future<List<Produk>> getAllProduk() async {
    final db = await database;
    final rows = await db.query(
      _tableProduk,
      orderBy: 'nama_produk COLLATE NOCASE ASC',
    );
    return rows.map(Produk.fromMap).toList();
  }

  Future<Produk?> getProdukById(int id) async {
    final db = await database;
    final rows = await db.query(
      _tableProduk,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return Produk.fromMap(rows.first);
  }

  Future<int> updateProduk(Produk produk) async {
    if (produk.id == null) {
      throw ArgumentError('Produk.id wajib diisi untuk update.');
    }
    if (produk.hargaDasar < 0) {
      throw ArgumentError('harga_dasar tidak boleh negatif.');
    }
    final db = await database;
    final data = produk.toMap()..remove('id');
    return db.update(
      _tableProduk,
      data,
      where: 'id = ?',
      whereArgs: [produk.id],
    );
  }

  Future<int> deleteProduk(int id) async {
    final db = await database;
    return db.delete(_tableProduk, where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // CRUD Agen
  // ---------------------------------------------------------------------------

  Future<int> insertAgen(Agen agen) async {
    final db = await database;
    final data = agen.toMap()..remove('id');
    return db.insert(_tableAgen, data);
  }

  Future<List<Agen>> getAllAgen() async {
    final db = await database;
    final rows = await db.query(
      _tableAgen,
      orderBy: 'nama_agen COLLATE NOCASE ASC',
    );
    return rows.map(Agen.fromMap).toList();
  }

  Future<Agen?> getAgenById(int id) async {
    final db = await database;
    final rows = await db.query(
      _tableAgen,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return Agen.fromMap(rows.first);
  }

  Future<int> updateAgen(Agen agen) async {
    if (agen.id == null) {
      throw ArgumentError('Agen.id wajib diisi untuk update.');
    }
    final db = await database;
    final data = agen.toMap()..remove('id');
    return db.update(_tableAgen, data, where: 'id = ?', whereArgs: [agen.id]);
  }

  Future<int> deleteAgen(int id) async {
    final db = await database;
    return db.delete(_tableAgen, where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // CRUD Transaksi & ItemTransaksi
  // ---------------------------------------------------------------------------

  void _validasiTransaksi(Transaksi transaksi) {
    if (transaksi.items.isEmpty) {
      throw ArgumentError('Transaksi minimal harus memiliki 1 item produk.');
    }
    for (final item in transaksi.items) {
      if (item.hargaDasar < 0) {
        throw ArgumentError(
          'harga_dasar untuk "${item.namaProduk}" tidak boleh negatif.',
        );
      }
      if (item.qtyBawa <= 0) {
        throw ArgumentError(
          'qty_bawa untuk "${item.namaProduk}" harus lebih dari 0.',
        );
      }
      if (item.qtyTerjual < 0 ||
          item.qtySisaLayak < 0 ||
          item.qtySisaRusak < 0) {
        throw ArgumentError(
          'Jumlah terjual dan sisa untuk "${item.namaProduk}" tidak boleh negatif.',
        );
      }
      if (transaksi.isSelesai && !item.isLaporanValid) {
        throw ArgumentError(
          'Laporan "${item.namaProduk}" belum valid: '
          'terjual + sisa layak + sisa rusak harus sama dengan qty_bawa (${item.qtyBawa}).',
        );
      }
    }
  }

  Future<int> insertTransaksi(Transaksi transaksi) async {
    _validasiTransaksi(transaksi);
    final db = await database;

    return db.transaction((txn) async {
      final headerData = transaksi.toMap()..remove('id');
      final transaksiId = await txn.insert(_tableTransaksi, headerData);

      for (final item in transaksi.items) {
        final itemData = item.copyWith(transaksiId: transaksiId).toMap()
          ..remove('id');
        await txn.insert(_tableItemTransaksi, itemData);
      }

      return transaksiId;
    });
  }

  Future<List<Transaksi>> getAllTransaksi() async {
    final db = await database;
    return _fetchTransaksiWithItems(db);
  }

  Future<Transaksi?> getTransaksiById(int id) async {
    final db = await database;
    final list = await _fetchTransaksiWithItems(
      db,
      where: 't.id = ?',
      whereArgs: [id],
    );
    if (list.isEmpty) {
      return null;
    }
    return list.first;
  }

  Future<List<ItemTransaksi>> getItemsByTransaksiId(int transaksiId) async {
    final db = await database;
    final rows = await db.query(
      _tableItemTransaksi,
      where: 'transaksi_id = ?',
      whereArgs: [transaksiId],
      orderBy: 'id ASC',
    );
    return rows.map(ItemTransaksi.fromMap).toList();
  }

  /// Memperbarui daftar item pada transaksi yang sudah ada dalam satu transaksi DB.
  Future<void> updateItemsTransaksi({
    required int transaksiId,
    required List<ItemTransaksi> items,
  }) async {
    if (items.isEmpty) {
      throw ArgumentError('Transaksi minimal harus memiliki 1 item produk.');
    }
    for (final item in items) {
      if (item.hargaDasar < 0) {
        throw ArgumentError(
          'harga_dasar untuk "${item.namaProduk}" tidak boleh negatif.',
        );
      }
      if (item.qtyBawa <= 0) {
        throw ArgumentError(
          'qty_bawa untuk "${item.namaProduk}" harus lebih dari 0.',
        );
      }
    }

    final db = await database;
    await db.transaction((txn) async {
      final headerRows = await txn.query(
        _tableTransaksi,
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [transaksiId],
        limit: 1,
      );
      if (headerRows.isEmpty) {
        throw ArgumentError('Transaksi dengan id $transaksiId tidak ditemukan.');
      }

      await txn.delete(
        _tableItemTransaksi,
        where: 'transaksi_id = ?',
        whereArgs: [transaksiId],
      );

      for (final item in items) {
        final itemData = item.copyWith(transaksiId: transaksiId).toMap()
          ..remove('id');
        await txn.insert(_tableItemTransaksi, itemData);
      }
    });
  }

  Future<int> updateTransaksi(Transaksi transaksi) async {
    if (transaksi.id == null) {
      throw ArgumentError('Transaksi.id wajib diisi untuk update.');
    }
    _validasiTransaksi(transaksi);
    final db = await database;

    return db.transaction((txn) async {
      final headerData = transaksi.toMap()..remove('id');
      final updated = await txn.update(
        _tableTransaksi,
        headerData,
        where: 'id = ?',
        whereArgs: [transaksi.id],
      );
      if (updated == 0) {
        return 0;
      }

      await txn.delete(
        _tableItemTransaksi,
        where: 'transaksi_id = ?',
        whereArgs: [transaksi.id],
      );

      for (final item in transaksi.items) {
        final itemData = item.copyWith(transaksiId: transaksi.id).toMap()
          ..remove('id');
        await txn.insert(_tableItemTransaksi, itemData);
      }

      return updated;
    });
  }

  /// Menyimpan laporan setoran sore dan mengubah status transaksi menjadi SELESAI.
  ///
  /// Hanya memperbarui kolom `qty_terjual`, `qty_sisa_layak`, dan `qty_sisa_rusak`
  /// sehingga snapshot `nama_produk`, `harga_dasar`, dan `qty_bawa` tetap utuh.
  Future<void> simpanLaporanSetoran({
    required int transaksiId,
    required List<ItemTransaksi> items,
  }) async {
    final db = await database;

    await db.transaction((txn) async {
      final headerRows = await txn.query(
        _tableTransaksi,
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [transaksiId],
        limit: 1,
      );
      if (headerRows.isEmpty) {
        throw ArgumentError(
          'Transaksi dengan id $transaksiId tidak ditemukan.',
        );
      }

      final existingRows = await txn.query(
        _tableItemTransaksi,
        columns: ['id', 'nama_produk', 'qty_bawa'],
        where: 'transaksi_id = ?',
        whereArgs: [transaksiId],
      );
      if (existingRows.isEmpty) {
        throw StateError('Transaksi tidak memiliki item produk.');
      }

      if (items.length != existingRows.length) {
        throw ArgumentError(
          'Semua item transaksi (${existingRows.length}) wajib dilaporkan.',
        );
      }

      final existingById = <int, Map<String, Object?>>{
        for (final row in existingRows) row['id'] as int: row,
      };
      final seenIds = <int>{};

      for (final item in items) {
        final itemId = item.id;
        if (itemId == null || !existingById.containsKey(itemId)) {
          throw ArgumentError(
            'Item laporan tidak cocok dengan transaksi $transaksiId.',
          );
        }
        if (!seenIds.add(itemId)) {
          throw ArgumentError(
            'Item dengan id $itemId tercatat lebih dari sekali.',
          );
        }

        final existing = existingById[itemId]!;
        final qtyBawaDb = (existing['qty_bawa'] as num).toInt();
        final namaProdukDb = existing['nama_produk'] as String;

        if (item.qtyTerjual < 0 ||
            item.qtySisaLayak < 0 ||
            item.qtySisaRusak < 0) {
          throw ArgumentError(
            'Jumlah terjual dan sisa untuk "$namaProdukDb" tidak boleh negatif.',
          );
        }

        final total = item.qtyTerjual + item.qtySisaLayak + item.qtySisaRusak;
        if (total != qtyBawaDb) {
          throw ArgumentError(
            'Validasi gagal untuk "$namaProdukDb": '
            'qty_terjual + qty_sisa_layak + qty_sisa_rusak ($total) '
            'harus sama dengan qty_bawa ($qtyBawaDb).',
          );
        }

        await txn.update(
          _tableItemTransaksi,
          {
            'qty_terjual': item.qtyTerjual,
            'qty_sisa_layak': item.qtySisaLayak,
            'qty_sisa_rusak': item.qtySisaRusak,
          },
          where: 'id = ? AND transaksi_id = ?',
          whereArgs: [itemId, transaksiId],
        );
      }

      await txn.update(
        _tableTransaksi,
        {'status': StatusTransaksi.selesai.value},
        where: 'id = ?',
        whereArgs: [transaksiId],
      );
    });
  }

  Future<int> deleteTransaksi(int id) async {
    final db = await database;
    return db.delete(_tableTransaksi, where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // Helper Query Rentang Tanggal & Status
  // ---------------------------------------------------------------------------

  Future<List<Transaksi>> getTransaksiByRentangTanggal({
    required DateTime mulai,
    required DateTime selesai,
    StatusTransaksi? status,
  }) async {
    final mulaiNormal = DateTime(mulai.year, mulai.month, mulai.day);
    final selesaiNormal = DateTime(selesai.year, selesai.month, selesai.day);
    if (mulaiNormal.isAfter(selesaiNormal)) {
      throw ArgumentError('Tanggal mulai tidak boleh setelah tanggal selesai.');
    }

    final db = await database;
    final conditions = <String>['t.tanggal >= ?', 't.tanggal <= ?'];
    final args = <Object?>[
      Transaksi.formatTanggal(mulaiNormal),
      Transaksi.formatTanggal(selesaiNormal),
    ];

    if (status != null) {
      conditions.add('t.status = ?');
      args.add(status.value);
    }

    return _fetchTransaksiWithItems(
      db,
      where: conditions.join(' AND '),
      whereArgs: args,
    );
  }

  Future<List<Transaksi>> getTransaksiByPeriode(
    PeriodeFilter periode, {
    DateTime? acuan,
    StatusTransaksi? status,
  }) async {
    final rentang = hitungRentangTanggal(periode, acuan: acuan);
    return getTransaksiByRentangTanggal(
      mulai: rentang.mulai,
      selesai: rentang.selesai,
      status: status,
    );
  }

  Future<List<Transaksi>> getTransaksiSelesaiByRentangTanggal({
    required DateTime mulai,
    required DateTime selesai,
  }) {
    return getTransaksiByRentangTanggal(
      mulai: mulai,
      selesai: selesai,
      status: StatusTransaksi.selesai,
    );
  }

  Future<List<Transaksi>> getTransaksiSelesaiByPeriode(
    PeriodeFilter periode, {
    DateTime? acuan,
  }) {
    return getTransaksiByPeriode(
      periode,
      acuan: acuan,
      status: StatusTransaksi.selesai,
    );
  }

  Future<List<Transaksi>> getTransaksiHariIni({DateTime? acuan}) {
    return getTransaksiByPeriode(PeriodeFilter.harian, acuan: acuan);
  }

  Future<List<Transaksi>> getTransaksiBerjalan() async {
    final db = await database;
    return _fetchTransaksiWithItems(
      db,
      where: 't.status = ?',
      whereArgs: [StatusTransaksi.berjalan.value],
    );
  }

  Future<List<Transaksi>> _fetchTransaksiWithItems(
    Database db, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    final whereClause = where == null ? '' : 'WHERE $where';
    final headerRows = await db.rawQuery('''
      SELECT
        t.id,
        t.agen_id,
        COALESCE(a.nama_agen, t.nama_agen) AS nama_agen,
        t.tanggal,
        t.status
      FROM $_tableTransaksi t
      LEFT JOIN $_tableAgen a ON a.id = t.agen_id
      $whereClause
      ORDER BY t.tanggal DESC, t.id DESC
      ''', whereArgs);

    if (headerRows.isEmpty) {
      return [];
    }

    final transaksiIds = headerRows.map((row) => row['id'] as int).toList();
    final itemsByTransaksi = <int, List<ItemTransaksi>>{};

    for (var i = 0; i < transaksiIds.length; i += _inClauseChunkSize) {
      final end = (i + _inClauseChunkSize < transaksiIds.length)
          ? i + _inClauseChunkSize
          : transaksiIds.length;
      final chunk = transaksiIds.sublist(i, end);
      final placeholders = List.filled(chunk.length, '?').join(', ');

      final itemRows = await db.query(
        _tableItemTransaksi,
        where: 'transaksi_id IN ($placeholders)',
        whereArgs: chunk,
        orderBy: 'id ASC',
      );

      for (final row in itemRows) {
        final item = ItemTransaksi.fromMap(row);
        final parentId = item.transaksiId;
        if (parentId != null) {
          itemsByTransaksi.putIfAbsent(parentId, () => []).add(item);
        }
      }
    }

    return headerRows.map((row) {
      final id = row['id'] as int;
      return Transaksi.fromMap(row, items: itemsByTransaksi[id] ?? const []);
    }).toList();
  }
}
