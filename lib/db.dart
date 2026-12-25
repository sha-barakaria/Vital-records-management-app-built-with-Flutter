import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class SavedAttachment {
  const SavedAttachment({
    required this.namaFile,
    required this.tipeFile,
    required this.pathFile,
  });

  final String namaFile;
  final String tipeFile;
  final String pathFile;
}

class LampiranStorage {
  LampiranStorage._();

  static const Set<String> allowedExtensions = {'jpg', 'jpeg', 'png', 'pdf'};
  static final Random _random = Random.secure();

  static Future<Directory> _lampiranDir() async {
    final baseDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(baseDir.path, 'lampiran'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static String? normalizedExtension(String fileName) {
    final ext = p.extension(fileName).toLowerCase().replaceFirst('.', '');
    if (!allowedExtensions.contains(ext)) return null;
    return ext == 'jpeg' ? 'jpg' : ext;
  }

  static Future<SavedAttachment> savePickedFile(PlatformFile picked) async {
    final ext = normalizedExtension(picked.name);
    if (ext == null) {
      throw const FormatException('Format file harus JPG, PNG, atau PDF');
    }

    final dir = await _lampiranDir();
    final suffix = List<int>.generate(
      4,
      (_) => _random.nextInt(256),
    ).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final uniqueName = '${DateTime.now().microsecondsSinceEpoch}_$suffix.$ext';
    final destFile = File(p.join(dir.path, uniqueName));

    try {
      final sink = destFile.openWrite();
      try {
        await for (final chunk in picked.readAsByteStream()) {
          sink.add(chunk);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      return SavedAttachment(
        namaFile: picked.name,
        tipeFile: ext == 'pdf' ? 'pdf' : 'image',
        pathFile: destFile.path,
      );
    } catch (_) {
      await deleteFileIfExists(destFile.path);
      rethrow;
    } finally {
      final tempPath = picked.path;
      if (tempPath != null && tempPath != destFile.path) {
        try {
          final tempDir = await getTemporaryDirectory();
          if (p.isWithin(tempDir.path, tempPath)) {
            await deleteFileIfExists(tempPath);
          }
        } catch (_) {}
      }
      try {
        await FilePicker.clearTemporaryFiles();
      } catch (_) {}
    }
  }

  static Future<void> deleteFileIfExists(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  static Future<void> deleteFilesIfExist(Iterable<String> paths) async {
    for (final path in paths) {
      await deleteFileIfExists(path);
    }
  }
}

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const String _dbName = 'arsip_vital.db';
  static const int _dbVersion = 1;

  static const Map<String, List<String>> _initialCategories = {
    'Kependudukan': ['KTP', 'Kartu Keluarga', 'Akta Kelahiran', 'Paspor'],
    'Pendidikan': ['Ijazah', 'Transkrip Nilai', 'Sertifikat'],
    'Kendaraan & Properti': ['SIM', 'STNK', 'BPKB', 'Sertifikat Tanah'],
    'Kesehatan': ['BPJS Kesehatan', 'Rekam Medis'],
    'Finansial': ['NPWP', 'Polis Asuransi'],
    'Pekerjaan': ['Kontrak Kerja', 'Surat Keterangan Kerja'],
    'Lainnya': ['Lainnya'],
  };

  Database? _database;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null) return existing;
    _database = await _open();
    return _database!;
  }

  Future<Database> _open() async {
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
      CREATE TABLE pengguna (
        id_pengguna INTEGER PRIMARY KEY AUTOINCREMENT,
        password_hash TEXT NOT NULL,
        pin_hash TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE folder (
        id_folder INTEGER PRIMARY KEY AUTOINCREMENT,
        id_pengguna INTEGER NOT NULL,
        nama_folder TEXT NOT NULL,
        level_kerahasiaan INTEGER NOT NULL CHECK (level_kerahasiaan IN (0, 1, 2)),
        tanggal_dibuat TEXT NOT NULL,
        FOREIGN KEY (id_pengguna) REFERENCES pengguna(id_pengguna) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE kategori (
        id_kategori INTEGER PRIMARY KEY AUTOINCREMENT,
        nama_kategori TEXT NOT NULL UNIQUE
      )
    ''');

    await db.execute('''
      CREATE TABLE jenis_dokumen (
        id_jenis INTEGER PRIMARY KEY AUTOINCREMENT,
        id_kategori INTEGER NOT NULL,
        nama_jenis TEXT NOT NULL,
        FOREIGN KEY (id_kategori) REFERENCES kategori(id_kategori) ON DELETE CASCADE,
        UNIQUE (id_kategori, nama_jenis)
      )
    ''');

    await db.execute('''
      CREATE TABLE dokumen (
        id_dokumen INTEGER PRIMARY KEY AUTOINCREMENT,
        id_folder INTEGER NOT NULL,
        id_jenis INTEGER NOT NULL,
        nama_dokumen TEXT NOT NULL,
        masa_berlaku_mulai TEXT,
        masa_berlaku_selesai TEXT,
        tanggal_ditambahkan TEXT NOT NULL,
        keterangan TEXT,
        FOREIGN KEY (id_folder) REFERENCES folder(id_folder) ON DELETE CASCADE,
        FOREIGN KEY (id_jenis) REFERENCES jenis_dokumen(id_jenis)
      )
    ''');

    await db.execute('''
      CREATE TABLE file_lampiran (
        id_file INTEGER PRIMARY KEY AUTOINCREMENT,
        id_dokumen INTEGER NOT NULL,
        nama_file TEXT NOT NULL,
        tipe_file TEXT NOT NULL,
        path_file TEXT NOT NULL,
        FOREIGN KEY (id_dokumen) REFERENCES dokumen(id_dokumen) ON DELETE CASCADE
      )
    ''');

    await _seedCategories(db);
  }

  Future<void> _seedCategories(Database db) async {
    for (final entry in _initialCategories.entries) {
      final categoryId = await db.insert('kategori', {
        'nama_kategori': entry.key,
      });
      for (final jenis in entry.value) {
        await db.insert('jenis_dokumen', {
          'id_kategori': categoryId,
          'nama_jenis': jenis,
        });
      }
    }
  }

  static String _todayIso() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  // --- Pengguna ---

  Future<Map<String, Object?>?> getPengguna() async {
    final db = await database;
    final rows = await db.query('pengguna', limit: 1);
    if (rows.isEmpty) return null;
    return rows.first;
  }

  Future<bool> hasPengguna() async {
    return (await getPengguna()) != null;
  }

  Future<int> insertPengguna({
    required String passwordHash,
    required String pinHash,
  }) async {
    final db = await database;
    return db.insert('pengguna', {
      'password_hash': passwordHash,
      'pin_hash': pinHash,
    });
  }

  Future<void> updatePinHash({
    required int idPengguna,
    required String pinHash,
  }) async {
    final db = await database;
    await db.update(
      'pengguna',
      {'pin_hash': pinHash},
      where: 'id_pengguna = ?',
      whereArgs: [idPengguna],
    );
  }

  // --- Ringkasan Beranda ---

  Future<({int folderCount, int dokumenCount})> getCounts() async {
    final db = await database;
    final folderRes = await db.rawQuery('SELECT COUNT(*) AS total FROM folder');
    final docRes = await db.rawQuery('SELECT COUNT(*) AS total FROM dokumen');
    final folderCount = Sqflite.firstIntValue(folderRes) ?? 0;
    final dokumenCount = Sqflite.firstIntValue(docRes) ?? 0;
    return (folderCount: folderCount, dokumenCount: dokumenCount);
  }

  Future<List<Map<String, Object?>>> getExpiringNormalDokumen() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        d.id_dokumen,
        d.nama_dokumen,
        d.masa_berlaku_selesai,
        f.id_folder,
        f.nama_folder,
        j.nama_jenis
      FROM dokumen d
      INNER JOIN folder f ON f.id_folder = d.id_folder
      INNER JOIN jenis_dokumen j ON j.id_jenis = d.id_jenis
      WHERE f.level_kerahasiaan = 0
        AND d.masa_berlaku_selesai IS NOT NULL
        AND d.masa_berlaku_selesai != ''
      ORDER BY d.masa_berlaku_selesai ASC
    ''');

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final limit = today.add(const Duration(days: 30));

    return rows.where((row) {
      final raw = row['masa_berlaku_selesai'] as String?;
      if (raw == null || raw.isEmpty) return false;
      final parsed = DateTime.tryParse(raw);
      if (parsed == null) return false;
      final dateOnly = DateTime(parsed.year, parsed.month, parsed.day);
      return !dateOnly.isAfter(limit);
    }).toList();
  }

  // --- Folder ---

  Future<List<Map<String, Object?>>> getFoldersWithCount() async {
    final db = await database;
    return db.rawQuery('''
      SELECT
        f.id_folder,
        f.id_pengguna,
        f.nama_folder,
        f.level_kerahasiaan,
        f.tanggal_dibuat,
        COUNT(d.id_dokumen) AS jumlah_dokumen
      FROM folder f
      LEFT JOIN dokumen d ON d.id_folder = f.id_folder
      GROUP BY f.id_folder
      ORDER BY f.level_kerahasiaan ASC, LOWER(f.nama_folder) ASC
    ''');
  }

  Future<Map<String, Object?>?> getFolderById(int idFolder) async {
    final db = await database;
    final rows = await db.query(
      'folder',
      where: 'id_folder = ?',
      whereArgs: [idFolder],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first;
  }

  Future<int> insertFolder({
    required int idPengguna,
    required String namaFolder,
    required int levelKerahasiaan,
  }) async {
    final db = await database;
    return db.insert('folder', {
      'id_pengguna': idPengguna,
      'nama_folder': namaFolder.trim(),
      'level_kerahasiaan': levelKerahasiaan,
      'tanggal_dibuat': _todayIso(),
    });
  }

  Future<void> updateFolder({
    required int idFolder,
    required String namaFolder,
    required int levelKerahasiaan,
  }) async {
    final db = await database;
    await db.update(
      'folder',
      {
        'nama_folder': namaFolder.trim(),
        'level_kerahasiaan': levelKerahasiaan,
      },
      where: 'id_folder = ?',
      whereArgs: [idFolder],
    );
  }

  Future<List<String>> deleteFolder(int idFolder) async {
    final db = await database;
    final fileRows = await db.rawQuery(
      '''
      SELECT fl.path_file
      FROM file_lampiran fl
      INNER JOIN dokumen d ON d.id_dokumen = fl.id_dokumen
      WHERE d.id_folder = ?
      ''',
      [idFolder],
    );
    final paths = fileRows
        .map((r) => r['path_file'] as String?)
        .whereType<String>()
        .toList();

    await db.delete('folder', where: 'id_folder = ?', whereArgs: [idFolder]);
    return paths;
  }

  // --- Kategori & Jenis Dokumen ---

  Future<List<Map<String, Object?>>> getKategoriList() async {
    final db = await database;
    return db.query('kategori', orderBy: 'id_kategori ASC');
  }

  Future<List<Map<String, Object?>>> getJenisByKategori(int idKategori) async {
    final db = await database;
    return db.query(
      'jenis_dokumen',
      where: 'id_kategori = ?',
      whereArgs: [idKategori],
      orderBy: 'id_jenis ASC',
    );
  }

  // --- Dokumen ---

  Future<List<Map<String, Object?>>> getDokumenByFolder(int idFolder) async {
    final db = await database;
    return db.rawQuery(
      '''
      SELECT
        d.id_dokumen,
        d.id_folder,
        d.id_jenis,
        d.nama_dokumen,
        d.masa_berlaku_mulai,
        d.masa_berlaku_selesai,
        d.tanggal_ditambahkan,
        d.keterangan,
        j.nama_jenis,
        k.id_kategori,
        k.nama_kategori,
        fl.id_file,
        fl.nama_file,
        fl.tipe_file,
        fl.path_file
      FROM dokumen d
      INNER JOIN jenis_dokumen j ON j.id_jenis = d.id_jenis
      INNER JOIN kategori k ON k.id_kategori = j.id_kategori
      LEFT JOIN file_lampiran fl ON fl.id_dokumen = d.id_dokumen
      WHERE d.id_folder = ?
      ORDER BY LOWER(d.nama_dokumen) ASC
      ''',
      [idFolder],
    );
  }

  Future<Map<String, Object?>?> getDokumenDetail(int idDokumen) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT
        d.id_dokumen,
        d.id_folder,
        d.id_jenis,
        d.nama_dokumen,
        d.masa_berlaku_mulai,
        d.masa_berlaku_selesai,
        d.tanggal_ditambahkan,
        d.keterangan,
        f.nama_folder,
        f.level_kerahasiaan,
        j.nama_jenis,
        k.id_kategori,
        k.nama_kategori,
        fl.id_file,
        fl.nama_file,
        fl.tipe_file,
        fl.path_file
      FROM dokumen d
      INNER JOIN folder f ON f.id_folder = d.id_folder
      INNER JOIN jenis_dokumen j ON j.id_jenis = d.id_jenis
      INNER JOIN kategori k ON k.id_kategori = j.id_kategori
      LEFT JOIN file_lampiran fl ON fl.id_dokumen = d.id_dokumen
      WHERE d.id_dokumen = ?
      LIMIT 1
      ''',
      [idDokumen],
    );
    if (rows.isEmpty) return null;
    return rows.first;
  }

  Future<int> insertDokumen({
    required int idFolder,
    required int idJenis,
    required String namaDokumen,
    String? masaBerlakuMulai,
    String? masaBerlakuSelesai,
    String? keterangan,
    required SavedAttachment attachment,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final docId = await txn.insert('dokumen', {
        'id_folder': idFolder,
        'id_jenis': idJenis,
        'nama_dokumen': namaDokumen.trim(),
        'masa_berlaku_mulai': masaBerlakuMulai,
        'masa_berlaku_selesai': masaBerlakuSelesai,
        'tanggal_ditambahkan': _todayIso(),
        'keterangan': (keterangan != null && keterangan.trim().isNotEmpty)
            ? keterangan.trim()
            : null,
      });

      await txn.insert('file_lampiran', {
        'id_dokumen': docId,
        'nama_file': attachment.namaFile,
        'tipe_file': attachment.tipeFile,
        'path_file': attachment.pathFile,
      });

      return docId;
    });
  }

  Future<List<String>> updateDokumen({
    required int idDokumen,
    required int idFolder,
    required int idJenis,
    required String namaDokumen,
    String? masaBerlakuMulai,
    String? masaBerlakuSelesai,
    String? keterangan,
    SavedAttachment? newAttachment,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      await txn.update(
        'dokumen',
        {
          'id_folder': idFolder,
          'id_jenis': idJenis,
          'nama_dokumen': namaDokumen.trim(),
          'masa_berlaku_mulai': masaBerlakuMulai,
          'masa_berlaku_selesai': masaBerlakuSelesai,
          'keterangan': (keterangan != null && keterangan.trim().isNotEmpty)
              ? keterangan.trim()
              : null,
        },
        where: 'id_dokumen = ?',
        whereArgs: [idDokumen],
      );

      final oldPaths = <String>[];
      if (newAttachment != null) {
        final existing = await txn.query(
          'file_lampiran',
          columns: ['path_file'],
          where: 'id_dokumen = ?',
          whereArgs: [idDokumen],
        );
        for (final row in existing) {
          final path = row['path_file'] as String?;
          if (path != null) oldPaths.add(path);
        }

        await txn.delete(
          'file_lampiran',
          where: 'id_dokumen = ?',
          whereArgs: [idDokumen],
        );
        await txn.insert('file_lampiran', {
          'id_dokumen': idDokumen,
          'nama_file': newAttachment.namaFile,
          'tipe_file': newAttachment.tipeFile,
          'path_file': newAttachment.pathFile,
        });
      }
      return oldPaths;
    });
  }

  Future<void> moveDokumen({
    required int idDokumen,
    required int targetFolderId,
  }) async {
    final db = await database;
    await db.update(
      'dokumen',
      {'id_folder': targetFolderId},
      where: 'id_dokumen = ?',
      whereArgs: [idDokumen],
    );
  }

  Future<List<String>> deleteDokumen(int idDokumen) async {
    final db = await database;
    final rows = await db.query(
      'file_lampiran',
      columns: ['path_file'],
      where: 'id_dokumen = ?',
      whereArgs: [idDokumen],
    );
    final paths = rows
        .map((r) => r['path_file'] as String?)
        .whereType<String>()
        .toList();

    await db.delete('dokumen', where: 'id_dokumen = ?', whereArgs: [idDokumen]);
    return paths;
  }

  // --- Cari ---

  Future<List<Map<String, Object?>>> searchDokumen(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final db = await database;
    final pattern = '%${trimmed.toLowerCase()}%';
    return db.rawQuery(
      '''
      SELECT
        d.id_dokumen,
        d.nama_dokumen,
        j.nama_jenis,
        f.id_folder,
        f.nama_folder,
        f.level_kerahasiaan
      FROM dokumen d
      INNER JOIN folder f ON f.id_folder = d.id_folder
      INNER JOIN jenis_dokumen j ON j.id_jenis = d.id_jenis
      WHERE LOWER(d.nama_dokumen) LIKE ?
         OR LOWER(j.nama_jenis) LIKE ?
      ORDER BY LOWER(d.nama_dokumen) ASC
      ''',
      [pattern, pattern],
    );
  }
}
