import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import '../models/produk.dart';
import '../models/karyawan.dart';
import '../models/pelanggan.dart';
import '../models/transaksi.dart';

// Pengelola basis data lokal SQLite (Singleton)
class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) {
      await _seedProdukAwal(_database!);
      return _database!;
    }
    _database = await _initDB('smartkasir.db');
    await _seedProdukAwal(_database!);
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    // Foreign key di SQLite mati secara bawaan, harus dinyalakan manual
    Future<void> aktifkanForeignKey(Database db) async {
      await db.execute('PRAGMA foreign_keys = ON');
    }

    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
      return await databaseFactory.openDatabase(
        filePath,
        options: OpenDatabaseOptions(
          version: 4,
          onConfigure: aktifkanForeignKey,
          onCreate: _createDB,
          onUpgrade: _onUpgradeDB,
        ),
      );
    } else {
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, filePath);
      return await openDatabase(
        path,
        version: 4,
        onConfigure: aktifkanForeignKey,
        onCreate: _createDB,
        onUpgrade: _onUpgradeDB,
      );
    }
  }

  Future<void> _seedProdukAwal(Database db) async {
    try {
      final count =
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM produk'),
          ) ??
          0;
      if (count == 0) {
        for (final produk in produkAwalSQLite) {
          await db.insert('produk', produk.toMap());
        }
      }
    } catch (_) {
      // Abaikan jika tabel produk belum terbentuk
    }
  }

  Future<void> _seedPelangganAwal(Database db) async {
    await db.rawInsert(
      "INSERT INTO pelanggan (kode_pelanggan, nama_pelanggan, nomor_wa, alamat, latitude, longitude, created_at) "
      "VALUES ('CUST-001', 'Warung Bu Siti', '081234567890', 'Jl. Hasan Basri No. 12, Banjarmasin', -3.298280, 114.588820, '2026-11-01 09:00:00')",
    );
    await db.rawInsert(
      "INSERT INTO pelanggan (kode_pelanggan, nama_pelanggan, nomor_wa, alamat, latitude, longitude, created_at) "
      "VALUES ('CUST-002', 'Budi Santoso', '085712345678', 'Jl. Kayu Tangi II No. 45, Banjarmasin', -3.295410, 114.582150, '2026-11-02 10:30:00')",
    );
  }

  // ===== SEEDING TRANSAKSI CONTOH (M14) =====
  Future<void> _seedTransaksiAwal(Database db) async {
    try {
      final now = DateTime.now();
      final tgl = now.toIso8601String();
      final kode = _kodeTanggal(now);

      final id1 = await db.insert('transaksi', {
        'nomor_faktur': 'INV-$kode-001',
        'tanggal_transaksi': tgl,
        'id_karyawan': 1,
        'id_pelanggan': 1,
        'total_item': 2,
        'total_belanja': 33000,
        'nominal_bayar': 50000,
        'nominal_kembali': 17000,
        'metode_pembayaran': 'TUNAI',
        'status_transaksi': 'SELESAI',
      });
      await db.insert('detail_transaksi', {
        'id_transaksi': id1,
        'id_produk': 1,
        'nama_produk': 'Kopi Susu Gula Aren 250ml',
        'harga_satuan': 18000,
        'jumlah_qty': 1,
        'subtotal': 18000,
      });
      await db.insert('detail_transaksi', {
        'id_transaksi': id1,
        'id_produk': 2,
        'nama_produk': 'Roti Bakar Cokelat Keju',
        'harga_satuan': 15000,
        'jumlah_qty': 1,
        'subtotal': 15000,
      });

      final id2 = await db.insert('transaksi', {
        'nomor_faktur': 'INV-$kode-002',
        'tanggal_transaksi': tgl,
        'id_karyawan': 1,
        'id_pelanggan': 2,
        'total_item': 2,
        'total_belanja': 26000,
        'nominal_bayar': 30000,
        'nominal_kembali': 4000,
        'metode_pembayaran': 'TUNAI',
        'status_transaksi': 'SELESAI',
      });
      await db.insert('detail_transaksi', {
        'id_transaksi': id2,
        'id_produk': 5,
        'nama_produk': 'Keripik Singkong Pedas Manis',
        'harga_satuan': 12000,
        'jumlah_qty': 1,
        'subtotal': 12000,
      });
      await db.insert('detail_transaksi', {
        'id_transaksi': id2,
        'id_produk': 6,
        'nama_produk': 'Pisang Goreng Pasir Crispy',
        'harga_satuan': 14000,
        'jumlah_qty': 1,
        'subtotal': 14000,
      });
    } catch (_) {
      // Abaikan jika seeding gagal
    }
  }

  String _kodeTanggal(DateTime d) {
    final bulan = d.month.toString().padLeft(2, '0');
    final hari = d.day.toString().padLeft(2, '0');
    return '${d.year}$bulan$hari';
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE produk (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kode_produk TEXT UNIQUE,
        nama_produk TEXT NOT NULL,
        kategori TEXT NOT NULL,
        harga_beli REAL NOT NULL,
        harga_jual REAL NOT NULL,
        stok INTEGER NOT NULL,
        gambar_path TEXT,
        diskon_persen INTEGER DEFAULT 0,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE karyawan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nama_karyawan TEXT NOT NULL,
        pin TEXT NOT NULL,
        peran TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE pelanggan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kode_pelanggan TEXT UNIQUE NOT NULL,
        nama_pelanggan TEXT NOT NULL,
        nomor_wa TEXT NOT NULL,
        alamat TEXT NOT NULL,
        latitude REAL,
        longitude REAL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE transaksi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nomor_faktur TEXT UNIQUE NOT NULL,
        tanggal_transaksi TEXT NOT NULL,
        id_karyawan INTEGER NOT NULL,
        id_pelanggan INTEGER,
        total_item INTEGER NOT NULL,
        total_belanja REAL NOT NULL,
        nominal_bayar REAL NOT NULL,
        nominal_kembali REAL NOT NULL,
        metode_pembayaran TEXT NOT NULL,
        status_transaksi TEXT DEFAULT 'SELESAI'
      )
    ''');

    await db.execute('''
      CREATE TABLE detail_transaksi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        id_transaksi INTEGER NOT NULL,
        id_produk INTEGER NOT NULL,
        nama_produk TEXT NOT NULL,
        harga_satuan REAL NOT NULL,
        jumlah_qty INTEGER NOT NULL,
        subtotal REAL NOT NULL,
        FOREIGN KEY (id_transaksi) REFERENCES transaksi (id) ON DELETE CASCADE,
        FOREIGN KEY (id_produk) REFERENCES produk (id) ON DELETE RESTRICT
      )
    ''');

    await _seedProdukAwal(db);

    await db.rawInsert(
      "INSERT INTO karyawan (nama_karyawan, pin, peran) VALUES ('Ahmad Kasir', '1234', 'Kasir')",
    );
    await db.rawInsert(
      "INSERT INTO karyawan (nama_karyawan, pin, peran) VALUES ('Siti Supervisor', '8888', 'Manajer')",
    );

    await _seedPelangganAwal(db);
    await _seedTransaksiAwal(db);
  }

  Future _onUpgradeDB(Database db, int oldVersion, int newVersion) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS produk (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kode_produk TEXT UNIQUE,
        nama_produk TEXT NOT NULL,
        kategori TEXT NOT NULL,
        harga_beli REAL NOT NULL,
        harga_jual REAL NOT NULL,
        stok INTEGER NOT NULL,
        gambar_path TEXT,
        diskon_persen INTEGER DEFAULT 0,
        created_at TEXT
      )
    ''');
    await _seedProdukAwal(db);

    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS karyawan (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          nama_karyawan TEXT NOT NULL,
          pin TEXT NOT NULL,
          peran TEXT NOT NULL
        )
      ''');
      final countKaryawan =
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM karyawan'),
          ) ??
          0;
      if (countKaryawan == 0) {
        await db.rawInsert(
          "INSERT INTO karyawan (nama_karyawan, pin, peran) VALUES ('Ahmad Kasir', '1234', 'Kasir')",
        );
        await db.rawInsert(
          "INSERT INTO karyawan (nama_karyawan, pin, peran) VALUES ('Siti Supervisor', '8888', 'Manajer')",
        );
      }
    }

    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS pelanggan (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          kode_pelanggan TEXT UNIQUE NOT NULL,
          nama_pelanggan TEXT NOT NULL,
          nomor_wa TEXT NOT NULL,
          alamat TEXT NOT NULL,
          latitude REAL,
          longitude REAL,
          created_at TEXT NOT NULL
        )
      ''');
      final countPelanggan =
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM pelanggan'),
          ) ??
          0;
      if (countPelanggan == 0) {
        await _seedPelangganAwal(db);
      }
    }

    if (oldVersion < 4) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS transaksi (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          nomor_faktur TEXT UNIQUE NOT NULL,
          tanggal_transaksi TEXT NOT NULL,
          id_karyawan INTEGER NOT NULL,
          id_pelanggan INTEGER,
          total_item INTEGER NOT NULL,
          total_belanja REAL NOT NULL,
          nominal_bayar REAL NOT NULL,
          nominal_kembali REAL NOT NULL,
          metode_pembayaran TEXT NOT NULL,
          status_transaksi TEXT DEFAULT 'SELESAI'
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS detail_transaksi (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          id_transaksi INTEGER NOT NULL,
          id_produk INTEGER NOT NULL,
          nama_produk TEXT NOT NULL,
          harga_satuan REAL NOT NULL,
          jumlah_qty INTEGER NOT NULL,
          subtotal REAL NOT NULL,
          FOREIGN KEY (id_transaksi) REFERENCES transaksi (id) ON DELETE CASCADE,
          FOREIGN KEY (id_produk) REFERENCES produk (id) ON DELETE RESTRICT
        )
      ''');

      final countTrx =
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM transaksi'),
          ) ??
          0;
      if (countTrx == 0) {
        await _seedTransaksiAwal(db);
      }
    }
  }

  // ===== TRANSAKSI POS (M14) =====

  // Transaksi ACID: simpan faktur, simpan rincian, potong stok.
  // Jika satu langkah gagal, SEMUANYA dibatalkan (rollback).
  Future<int> simpanTransaksi(
    Transaksi transaksi,
    List<DetailTransaksi> details,
  ) async {
    final db = await instance.database;
    return await db.transaction<int>((txn) async {
      // 1. Simpan faktur induk
      final idTransaksi = await txn.insert('transaksi', transaksi.toMap());

      for (final item in details) {
        // 2. Cek stok terkini DI DALAM transaksi
        final rows = await txn.query(
          'produk',
          columns: ['stok'],
          where: 'id = ?',
          whereArgs: [item.idProduk],
        );
        final stokSaatIni = rows.isEmpty ? 0 : rows.first['stok'] as int;
        if (stokSaatIni < item.jumlahQty) {
          // Exception memicu rollback otomatis
          throw Exception('Stok ${item.namaProduk} tidak mencukupi');
        }

        // 3. Simpan rincian barang
        final detail = DetailTransaksi(
          idTransaksi: idTransaksi,
          idProduk: item.idProduk,
          namaProduk: item.namaProduk,
          hargaSatuan: item.hargaSatuan,
          jumlahQty: item.jumlahQty,
          subtotal: item.subtotal,
        );
        await txn.insert('detail_transaksi', detail.toMap());

        // 4. Potong stok
        await txn.rawUpdate(
          'UPDATE produk SET stok = stok - ? WHERE id = ?',
          [item.jumlahQty, item.idProduk],
        );
      }
      return idTransaksi;
    });
  }

  Future<List<Transaksi>> getAllTransaksi() async {
    final db = await instance.database;
    final result = await db.rawQuery('''
      SELECT t.*, k.nama_karyawan AS nama_karyawan, p.nama_pelanggan AS nama_pelanggan
      FROM transaksi t
      LEFT JOIN karyawan k ON t.id_karyawan = k.id
      LEFT JOIN pelanggan p ON t.id_pelanggan = p.id
      ORDER BY t.id DESC
    ''');
    return result.map((json) => Transaksi.fromMap(json)).toList();
  }

  Future<List<DetailTransaksi>> getDetailTransaksi(int idTransaksi) async {
    final db = await instance.database;
    final result = await db.query(
      'detail_transaksi',
      where: 'id_transaksi = ?',
      whereArgs: [idTransaksi],
      orderBy: 'id ASC',
    );
    return result.map((json) => DetailTransaksi.fromMap(json)).toList();
  }

  Future<Map<String, dynamic>> getRingkasanOmzetHariIni() async {
    final db = await instance.database;
    final now = DateTime.now();
    final bulan = now.month.toString().padLeft(2, '0');
    final hari = now.day.toString().padLeft(2, '0');
    final prefix = '${now.year}-$bulan-$hari';

    final result = await db.rawQuery('''
      SELECT
        COALESCE(SUM(total_belanja), 0) AS total_omzet,
        COUNT(*) AS total_transaksi,
        COALESCE(SUM(total_item), 0) AS total_item_terjual
      FROM transaksi
      WHERE tanggal_transaksi LIKE ?
    ''', ['$prefix%']);

    if (result.isNotEmpty) {
      return {
        'total_omzet': (result[0]['total_omzet'] as num).toDouble(),
        'total_transaksi': result[0]['total_transaksi'] as int,
        'total_item_terjual': (result[0]['total_item_terjual'] as num).toInt(),
      };
    }
    return {'total_omzet': 0.0, 'total_transaksi': 0, 'total_item_terjual': 0};
  }

  Future<String> generateNomorFaktur() async {
    final db = await instance.database;
    final kode = _kodeTanggal(DateTime.now());
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS jumlah FROM transaksi WHERE nomor_faktur LIKE ?',
      ['INV-$kode-%'],
    );
    final urutan = (Sqflite.firstIntValue(result) ?? 0) + 1;
    return 'INV-$kode-${urutan.toString().padLeft(3, '0')}';
  }

  // ===== CRUD PELANGGAN (M13) =====
  Future<int> insertPelanggan(Pelanggan pelanggan) async {
    final db = await instance.database;
    return await db.insert('pelanggan', pelanggan.toMap());
  }

  Future<List<Pelanggan>> getAllPelanggan() async {
    final db = await instance.database;
    final result = await db.query('pelanggan', orderBy: 'id DESC');
    return result.map((json) => Pelanggan.fromMap(json)).toList();
  }

  Future<List<Pelanggan>> searchPelanggan(String keyword) async {
    final db = await instance.database;
    final result = await db.query(
      'pelanggan',
      where:
          'nama_pelanggan LIKE ? OR nomor_wa LIKE ? OR kode_pelanggan LIKE ?',
      whereArgs: ['%$keyword%', '%$keyword%', '%$keyword%'],
      orderBy: 'id DESC',
    );
    return result.map((json) => Pelanggan.fromMap(json)).toList();
  }

  Future<int> updatePelanggan(Pelanggan pelanggan) async {
    final db = await instance.database;
    return await db.update(
      'pelanggan',
      pelanggan.toMap(),
      where: 'id = ?',
      whereArgs: [pelanggan.id],
    );
  }

  Future<int> deletePelanggan(int id) async {
    final db = await instance.database;
    return await db.delete('pelanggan', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> countPelanggan() async {
    final db = await instance.database;
    final result = await db.rawQuery('SELECT COUNT(*) as total FROM pelanggan');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  // ===== CRUD KARYAWAN (M12) =====
  Future<int> insertKaryawan(Karyawan karyawan) async {
    final db = await instance.database;
    return await db.insert('karyawan', karyawan.toMap());
  }

  Future<List<Karyawan>> getAllKaryawan() async {
    final db = await instance.database;
    final result = await db.query('karyawan', orderBy: 'id ASC');
    return result.map((json) => Karyawan.fromMap(json)).toList();
  }

  Future<int> updateKaryawan(Karyawan karyawan) async {
    final db = await instance.database;
    return await db.update(
      'karyawan',
      karyawan.toMap(),
      where: 'id = ?',
      whereArgs: [karyawan.id],
    );
  }

  Future<int> deleteKaryawan(int id) async {
    final db = await instance.database;
    return await db.delete('karyawan', where: 'id = ?', whereArgs: [id]);
  }

  // ===== CRUD PRODUK (M11) =====
  Future<int> insertProduk(Produk produk) async {
    final db = await instance.database;
    return await db.insert('produk', produk.toMap());
  }

  Future<List<Produk>> getAllProduk() async {
    final db = await instance.database;
    final result = await db.query('produk', orderBy: 'id DESC');
    return result.map((json) => Produk.fromMap(json)).toList();
  }

  Future<List<Produk>> getProdukByKategori(String kategori) async {
    final db = await instance.database;
    if (kategori == 'Semua') return await getAllProduk();
    final result = await db.query(
      'produk',
      where: 'kategori = ?',
      whereArgs: [kategori],
      orderBy: 'id DESC',
    );
    return result.map((json) => Produk.fromMap(json)).toList();
  }

  Future<List<Produk>> searchProduk(String keyword) async {
    final db = await instance.database;
    final result = await db.query(
      'produk',
      where: 'nama_produk LIKE ?',
      whereArgs: ['%$keyword%'],
      orderBy: 'id DESC',
    );
    return result.map((json) => Produk.fromMap(json)).toList();
  }

  Future<int> updateProduk(Produk produk) async {
    final db = await instance.database;
    return await db.update(
      'produk',
      produk.toMap(),
      where: 'id = ?',
      whereArgs: [produk.id],
    );
  }

  Future<int> deleteProduk(int id) async {
    final db = await instance.database;
    return await db.delete('produk', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> countProduk() async {
    final db = await instance.database;
    final result = await db.rawQuery('SELECT COUNT(*) as total FROM produk');
    return Sqflite.firstIntValue(result) ?? 0;
  }
}