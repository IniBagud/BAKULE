import 'item_transaksi.dart';

enum StatusTransaksi {
  berjalan('BERJALAN'),
  selesai('SELESAI');

  const StatusTransaksi(this.value);

  final String value;

  static StatusTransaksi fromString(String raw) {
    for (final status in StatusTransaksi.values) {
      if (status.value == raw) {
        return status;
      }
    }
    throw ArgumentError('Status transaksi tidak dikenal: $raw');
  }
}

class Transaksi {
  const Transaksi({
    this.id,
    this.agenId,
    required this.namaAgen,
    required this.tanggal,
    this.status = StatusTransaksi.berjalan,
    this.items = const [],
  });

  final int? id;
  final int? agenId;

  /// Nama agen saat transaksi dibuat (juga dipakai sebagai fallback bila agen dihapus).
  final String namaAgen;

  final DateTime tanggal;
  final StatusTransaksi status;
  final List<ItemTransaksi> items;

  static String formatTanggal(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static DateTime parseTanggal(String raw) {
    final parsed = DateTime.parse(raw);
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  String get tanggalIso => formatTanggal(tanggal);

  bool get isBerjalan => status == StatusTransaksi.berjalan;

  bool get isSelesai => status == StatusTransaksi.selesai;

  int get totalDibawa => items.fold(0, (sum, item) => sum + item.qtyBawa);

  int get totalTerjual => items.fold(0, (sum, item) => sum + item.qtyTerjual);

  int get totalSisaLayak =>
      items.fold(0, (sum, item) => sum + item.qtySisaLayak);

  int get totalSisaRusak =>
      items.fold(0, (sum, item) => sum + item.qtySisaRusak);

  int get totalWajibSetor =>
      items.fold(0, (sum, item) => sum + item.subtotalSetor);

  bool get isLaporanValid =>
      items.isNotEmpty && items.every((item) => item.isLaporanValid);

  Transaksi copyWith({
    int? id,
    int? agenId,
    String? namaAgen,
    DateTime? tanggal,
    StatusTransaksi? status,
    List<ItemTransaksi>? items,
  }) {
    return Transaksi(
      id: id ?? this.id,
      agenId: agenId ?? this.agenId,
      namaAgen: namaAgen ?? this.namaAgen,
      tanggal: tanggal ?? this.tanggal,
      status: status ?? this.status,
      items: items ?? this.items,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'agen_id': agenId,
      'nama_agen': namaAgen,
      'tanggal': tanggalIso,
      'status': status.value,
    };
  }

  factory Transaksi.fromMap(
    Map<String, dynamic> map, {
    List<ItemTransaksi> items = const [],
  }) {
    return Transaksi(
      id: map['id'] as int?,
      agenId: map['agen_id'] as int?,
      namaAgen: map['nama_agen'] as String,
      tanggal: parseTanggal(map['tanggal'] as String),
      status: StatusTransaksi.fromString(map['status'] as String),
      items: items,
    );
  }
}
