import 'produk.dart';

class ItemTransaksi {
  const ItemTransaksi({
    this.id,
    this.transaksiId,
    this.produkId,
    required this.namaProduk,
    required this.hargaDasar,
    required this.qtyBawa,
    this.qtyTerjual = 0,
    this.qtySisaLayak = 0,
    this.qtySisaRusak = 0,
  });

  final int? id;
  final int? transaksiId;
  final int? produkId;

  /// Snapshot nama produk saat transaksi dibuat.
  final String namaProduk;

  /// Snapshot harga dasar saat transaksi dibuat (dalam Rupiah).
  final int hargaDasar;

  final int qtyBawa;
  final int qtyTerjual;
  final int qtySisaLayak;
  final int qtySisaRusak;

  factory ItemTransaksi.fromProduk({
    required Produk produk,
    required int qtyBawa,
    int? transaksiId,
  }) {
    return ItemTransaksi(
      transaksiId: transaksiId,
      produkId: produk.id,
      namaProduk: produk.namaProduk,
      hargaDasar: produk.hargaDasar,
      qtyBawa: qtyBawa,
    );
  }

  int get totalTerhitung => qtyTerjual + qtySisaLayak + qtySisaRusak;

  /// Validasi wajib pelaporan sore:
  /// qty_terjual + qty_sisa_layak + qty_sisa_rusak == qty_bawa.
  bool get isLaporanValid =>
      qtyBawa > 0 &&
      qtyTerjual >= 0 &&
      qtySisaLayak >= 0 &&
      qtySisaRusak >= 0 &&
      totalTerhitung == qtyBawa;

  int get subtotalSetor => qtyTerjual * hargaDasar;

  ItemTransaksi copyWith({
    int? id,
    int? transaksiId,
    int? produkId,
    String? namaProduk,
    int? hargaDasar,
    int? qtyBawa,
    int? qtyTerjual,
    int? qtySisaLayak,
    int? qtySisaRusak,
  }) {
    return ItemTransaksi(
      id: id ?? this.id,
      transaksiId: transaksiId ?? this.transaksiId,
      produkId: produkId ?? this.produkId,
      namaProduk: namaProduk ?? this.namaProduk,
      hargaDasar: hargaDasar ?? this.hargaDasar,
      qtyBawa: qtyBawa ?? this.qtyBawa,
      qtyTerjual: qtyTerjual ?? this.qtyTerjual,
      qtySisaLayak: qtySisaLayak ?? this.qtySisaLayak,
      qtySisaRusak: qtySisaRusak ?? this.qtySisaRusak,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      if (transaksiId != null) 'transaksi_id': transaksiId,
      'produk_id': produkId,
      'nama_produk': namaProduk,
      'harga_dasar': hargaDasar,
      'qty_bawa': qtyBawa,
      'qty_terjual': qtyTerjual,
      'qty_sisa_layak': qtySisaLayak,
      'qty_sisa_rusak': qtySisaRusak,
    };
  }

  factory ItemTransaksi.fromMap(Map<String, dynamic> map) {
    return ItemTransaksi(
      id: map['id'] as int?,
      transaksiId: map['transaksi_id'] as int?,
      produkId: map['produk_id'] as int?,
      namaProduk: map['nama_produk'] as String,
      hargaDasar: (map['harga_dasar'] as num).toInt(),
      qtyBawa: (map['qty_bawa'] as num).toInt(),
      qtyTerjual: (map['qty_terjual'] as num? ?? 0).toInt(),
      qtySisaLayak: (map['qty_sisa_layak'] as num? ?? 0).toInt(),
      qtySisaRusak: (map['qty_sisa_rusak'] as num? ?? 0).toInt(),
    );
  }
}
