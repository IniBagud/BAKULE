class Produk {
  const Produk({
    this.id,
    required this.namaProduk,
    required this.hargaDasar,
  });

  final int? id;
  final String namaProduk;
  final int hargaDasar;

  Produk copyWith({
    int? id,
    String? namaProduk,
    int? hargaDasar,
  }) {
    return Produk(
      id: id ?? this.id,
      namaProduk: namaProduk ?? this.namaProduk,
      hargaDasar: hargaDasar ?? this.hargaDasar,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'nama_produk': namaProduk,
      'harga_dasar': hargaDasar,
    };
  }

  factory Produk.fromMap(Map<String, dynamic> map) {
    return Produk(
      id: map['id'] as int?,
      namaProduk: map['nama_produk'] as String,
      hargaDasar: (map['harga_dasar'] as num).toInt(),
    );
  }
}
