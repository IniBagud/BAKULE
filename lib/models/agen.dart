class Agen {
  const Agen({
    this.id,
    required this.namaAgen,
    this.noHp,
  });

  final int? id;
  final String namaAgen;
  final String? noHp;

  Agen copyWith({
    int? id,
    String? namaAgen,
    String? noHp,
    bool clearNoHp = false,
  }) {
    return Agen(
      id: id ?? this.id,
      namaAgen: namaAgen ?? this.namaAgen,
      noHp: clearNoHp ? null : (noHp ?? this.noHp),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'nama_agen': namaAgen,
      'no_hp': noHp,
    };
  }

  factory Agen.fromMap(Map<String, dynamic> map) {
    return Agen(
      id: map['id'] as int?,
      namaAgen: map['nama_agen'] as String,
      noHp: map['no_hp'] as String?,
    );
  }
}
