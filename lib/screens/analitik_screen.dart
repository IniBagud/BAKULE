import 'package:flutter/material.dart';

import '../models/transaksi.dart';
import '../services/local_db.dart';

class _RingkasanPenjualan {
  const _RingkasanPenjualan({
    required this.totalTransaksi,
    required this.totalUangMasuk,
    required this.totalDibawa,
    required this.totalTerjual,
    required this.totalSisaLayak,
    required this.totalSisaRusak,
  });

  final int totalTransaksi;
  final int totalUangMasuk;
  final int totalDibawa;
  final int totalTerjual;
  final int totalSisaLayak;
  final int totalSisaRusak;

  double get rasioLaku =>
      totalDibawa == 0 ? 0.0 : (totalTerjual / totalDibawa).clamp(0.0, 1.0);

  double get persentaseLaku =>
      totalDibawa == 0 ? 0.0 : (totalTerjual / totalDibawa) * 100.0;
}

class _ProdukTerlaris {
  _ProdukTerlaris({
    required this.namaProduk,
  });

  final String namaProduk;
  int totalTerjual = 0;
  int totalDibawa = 0;
  int totalSetoran = 0;

  double get rasioLaku =>
      totalDibawa == 0 ? 0.0 : (totalTerjual / totalDibawa).clamp(0.0, 1.0);
}

class _PerformaAgen {
  _PerformaAgen({
    required this.namaAgen,
  });

  final String namaAgen;
  int jumlahSesi = 0;
  final Set<String> _tanggalUnik = {};
  int totalDibawa = 0;
  int totalTerjual = 0;
  int totalSisaRusak = 0;
  int totalSetoran = 0;

  int get jumlahHari => _tanggalUnik.length;

  double get rasioLaku =>
      totalDibawa == 0 ? 0.0 : (totalTerjual / totalDibawa).clamp(0.0, 1.0);

  double get persentaseLaku =>
      totalDibawa == 0 ? 0.0 : (totalTerjual / totalDibawa) * 100.0;

  void tambahTransaksi(Transaksi transaksi) {
    jumlahSesi++;
    _tanggalUnik.add(transaksi.tanggalIso);
    totalDibawa += transaksi.totalDibawa;
    totalTerjual += transaksi.totalTerjual;
    totalSisaRusak += transaksi.totalSisaRusak;
    totalSetoran += transaksi.totalWajibSetor;
  }
}

class AnalitikScreen extends StatefulWidget {
  const AnalitikScreen({super.key});

  @override
  State<AnalitikScreen> createState() => _AnalitikScreenState();
}

class _AnalitikScreenState extends State<AnalitikScreen> {
  PeriodeFilter _selectedPeriode = PeriodeFilter.harian;
  RentangTanggal _rentangAktif =
      LocalDb.hitungRentangTanggal(PeriodeFilter.harian);

  bool _isLoading = true;
  String? _errorMessage;
  int _requestToken = 0;

  _RingkasanPenjualan _ringkasan = const _RingkasanPenjualan(
    totalTransaksi: 0,
    totalUangMasuk: 0,
    totalDibawa: 0,
    totalTerjual: 0,
    totalSisaLayak: 0,
    totalSisaRusak: 0,
  );
  List<_ProdukTerlaris> _produkTerlaris = [];
  List<_PerformaAgen> _performaAgen = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final token = ++_requestToken;
    final periode = _selectedPeriode;
    final rentang = LocalDb.hitungRentangTanggal(periode);

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _rentangAktif = rentang;
    });

    try {
      final transaksiList = await LocalDb.instance.getTransaksiSelesaiByPeriode(
        periode,
      );
      if (!mounted || token != _requestToken) return;

      _hitungAnalitik(transaksiList);
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || token != _requestToken) return;
      setState(() {
        _errorMessage = 'Gagal memuat analitik: $e';
        _isLoading = false;
      });
    }
  }

  void _hitungAnalitik(List<Transaksi> transaksiList) {
    var totalUangMasuk = 0;
    var totalDibawa = 0;
    var totalTerjual = 0;
    var totalSisaLayak = 0;
    var totalSisaRusak = 0;

    final produkMap = <String, _ProdukTerlaris>{};
    final agenMap = <String, _PerformaAgen>{};

    for (final trx in transaksiList) {
      totalUangMasuk += trx.totalWajibSetor;
      totalDibawa += trx.totalDibawa;
      totalTerjual += trx.totalTerjual;
      totalSisaLayak += trx.totalSisaLayak;
      totalSisaRusak += trx.totalSisaRusak;

      final agenKey = trx.agenId != null
          ? 'id:${trx.agenId}'
          : 'nama:${trx.namaAgen.trim().toLowerCase()}';
      final agenStat = agenMap.putIfAbsent(
        agenKey,
        () => _PerformaAgen(namaAgen: trx.namaAgen),
      );
      agenStat.tambahTransaksi(trx);

      for (final item in trx.items) {
        final produkKey = item.produkId != null
            ? 'id:${item.produkId}'
            : 'nama:${item.namaProduk.trim().toLowerCase()}';
        final produkStat = produkMap.putIfAbsent(
          produkKey,
          () => _ProdukTerlaris(namaProduk: item.namaProduk),
        );
        produkStat.totalTerjual += item.qtyTerjual;
        produkStat.totalDibawa += item.qtyBawa;
        produkStat.totalSetoran += item.subtotalSetor;
      }
    }

    final produkSorted = produkMap.values.toList()
      ..sort((a, b) {
        final byQty = b.totalTerjual.compareTo(a.totalTerjual);
        if (byQty != 0) return byQty;
        final bySetoran = b.totalSetoran.compareTo(a.totalSetoran);
        if (bySetoran != 0) return bySetoran;
        return a.namaProduk.toLowerCase().compareTo(b.namaProduk.toLowerCase());
      });

    final agenSorted = agenMap.values.toList()
      ..sort((a, b) {
        final bySetoran = b.totalSetoran.compareTo(a.totalSetoran);
        if (bySetoran != 0) return bySetoran;
        final byPersen = b.persentaseLaku.compareTo(a.persentaseLaku);
        if (byPersen != 0) return byPersen;
        return a.namaAgen.toLowerCase().compareTo(b.namaAgen.toLowerCase());
      });

    _ringkasan = _RingkasanPenjualan(
      totalTransaksi: transaksiList.length,
      totalUangMasuk: totalUangMasuk,
      totalDibawa: totalDibawa,
      totalTerjual: totalTerjual,
      totalSisaLayak: totalSisaLayak,
      totalSisaRusak: totalSisaRusak,
    );
    _produkTerlaris = produkSorted;
    _performaAgen = agenSorted;
  }

  void _onPeriodeChanged(PeriodeFilter periode) {
    if (_selectedPeriode == periode) return;
    _selectedPeriode = periode;
    _loadData();
  }

  String _formatRupiah(int amount) {
    final digits = amount.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final reversedIndex = digits.length - i;
      buffer.write(digits[i]);
      if (reversedIndex > 1 && reversedIndex % 3 == 1) {
        buffer.write('.');
      }
    }
    return 'Rp $buffer';
  }

  String _formatPersen(double value) {
    final rounded = value.round();
    if ((value - rounded).abs() < 0.05) {
      return '$rounded%';
    }
    return '${value.toStringAsFixed(1)}%';
  }

  String _formatTanggalPendek(DateTime date) {
    const namaBulan = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day} ${namaBulan[date.month - 1]} ${date.year}';
  }

  String _formatRentangLabel(RentangTanggal rentang) {
    final mulai = rentang.mulai;
    final selesai = rentang.selesai;
    if (mulai.year == selesai.year &&
        mulai.month == selesai.month &&
        mulai.day == selesai.day) {
      return _formatTanggalPendek(mulai);
    }
    return '${_formatTanggalPendek(mulai)} – ${_formatTanggalPendek(selesai)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Analitik & Performa'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<PeriodeFilter>(
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                ),
                segments: PeriodeFilter.values
                    .map(
                      (periode) => ButtonSegment<PeriodeFilter>(
                        value: periode,
                        label: Text(
                          periode.label,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    )
                    .toList(),
                selected: {_selectedPeriode},
                onSelectionChanged: (selection) {
                  if (selection.isNotEmpty) {
                    _onPeriodeChanged(selection.first);
                  }
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: Row(
              children: [
                Icon(
                  Icons.date_range_outlined,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Periode: ${_formatRentangLabel(_rentangAktif)} (SELESAI)',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadData,
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (_ringkasan.totalTransaksi == 0) {
      return RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 60),
            Icon(
              Icons.insights_outlined,
              size: 56,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(
              'Belum ada transaksi SELESAI pada periode ${_selectedPeriode.label.toLowerCase()}.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _buildRingkasanCard(),
          const SizedBox(height: 20),
          _buildSectionHeader(
            'Produk Terlaris',
            Icons.local_fire_department_outlined,
          ),
          const SizedBox(height: 8),
          _buildProdukTerlarisCard(),
          const SizedBox(height: 20),
          _buildSectionHeader(
            'Performa per Agen',
            Icons.groups_outlined,
          ),
          const SizedBox(height: 8),
          ...List.generate(_performaAgen.length, (index) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildPerformaAgenCard(index + 1, _performaAgen[index]),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildRingkasanCard() {
    final theme = Theme.of(context);
    final r = _ringkasan;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Total Uang Masuk',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _formatRupiah(r.totalUangMasuk),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Persentase Laku',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  _formatPersen(r.persentaseLaku),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: r.rasioLaku,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildStatTile(
                    label: 'Dibawa',
                    value: '${r.totalDibawa}',
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildStatTile(
                    label: 'Terjual',
                    value: '${r.totalTerjual}',
                    color: Colors.green.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildStatTile(
                    label: 'Sisa Layak',
                    value: '${r.totalSisaLayak}',
                    color: Colors.orange.shade800,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildStatTile(
                    label: 'Sisa Rusak',
                    value: '${r.totalSisaRusak}',
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatTile({
    required String label,
    required String value,
    required Color color,
  }) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProdukTerlarisCard() {
    final theme = Theme.of(context);
    final maxTerjual =
        _produkTerlaris.isEmpty ? 0 : _produkTerlaris.first.totalTerjual;

    return Card(
      margin: EdgeInsets.zero,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _produkTerlaris.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final produk = _produkTerlaris[index];
          final progress = maxTerjual == 0
              ? 0.0
              : (produk.totalTerjual / maxTerjual).clamp(0.0, 1.0);

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: index == 0
                      ? theme.colorScheme.primaryContainer
                      : theme.colorScheme.surfaceContainerHighest,
                  child: Text(
                    '${index + 1}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: index == 0
                          ? theme.colorScheme.onPrimaryContainer
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        produk.namaProduk,
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${produk.totalTerjual} terjual',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      _formatRupiah(produk.totalSetoran),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildPerformaAgenCard(int rank, _PerformaAgen agen) {
    final theme = Theme.of(context);
    final sesiLabel = agen.jumlahSesi == agen.jumlahHari
        ? '${agen.jumlahSesi} sesi'
        : '${agen.jumlahSesi} sesi • ${agen.jumlahHari} hari';

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: rank == 1
                      ? theme.colorScheme.primaryContainer
                      : theme.colorScheme.surfaceContainerHighest,
                  child: Text(
                    '#$rank',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: rank == 1
                          ? theme.colorScheme.onPrimaryContainer
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        agen.namaAgen,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sesiLabel,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  _formatRupiah(agen.totalSetoran),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Terjual ${agen.totalTerjual} / ${agen.totalDibawa} pcs',
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  _formatPersen(agen.persentaseLaku),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: agen.rasioLaku,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 8),
            Text(
              'Sisa rusak: ${agen.totalSisaRusak} pcs',
              style: theme.textTheme.bodySmall?.copyWith(
                color: agen.totalSisaRusak > 0
                    ? theme.colorScheme.error
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
