import 'package:flutter/material.dart';

import 'models/transaksi.dart';
import 'screens/ambil_barang_screen.dart';
import 'screens/analitik_screen.dart';
import 'screens/master_screen.dart';
import 'screens/setoran_screen.dart';
import 'services/local_db.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bakule',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  Widget _buildActiveTab() {
    switch (_selectedIndex) {
      case 0:
        return const _BerandaTab();
      case 1:
        return const AnalitikScreen();
      case 2:
        return const MasterScreen();
      default:
        return const _BerandaTab();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _buildActiveTab(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          if (_selectedIndex == index) return;
          setState(() {
            _selectedIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.insights_outlined),
            activeIcon: Icon(Icons.insights),
            label: 'Analitik',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.inventory_2_outlined),
            activeIcon: Icon(Icons.inventory_2),
            label: 'Master Data',
          ),
        ],
      ),
    );
  }
}

class _BerandaTab extends StatefulWidget {
  const _BerandaTab();

  @override
  State<_BerandaTab> createState() => _BerandaTabState();
}

class _BerandaTabState extends State<_BerandaTab> {
  List<Transaksi> _transaksiHariIni = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await LocalDb.instance.getTransaksiHariIni();
      if (!mounted) return;
      setState(() {
        _transaksiHariIni = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat data hari ini: $e';
        _isLoading = false;
      });
    }
  }

  int get _totalUangMasuk => _transaksiHariIni
      .where((trx) => trx.isSelesai)
      .fold(0, (sum, trx) => sum + trx.totalWajibSetor);

  int get _totalProdukDibawa =>
      _transaksiHariIni.fold(0, (sum, trx) => sum + trx.totalDibawa);

  int get _totalSisaLayak => _transaksiHariIni
      .where((trx) => trx.isSelesai)
      .fold(0, (sum, trx) => sum + trx.totalSisaLayak);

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

  String _formatTanggalHariIni(DateTime date) {
    const namaHari = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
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
    return '${namaHari[date.weekday - 1]}, ${date.day} ${namaBulan[date.month - 1]} ${date.year}';
  }

  Future<void> _openAmbilBarang() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const AmbilBarangScreen(),
      ),
    );
    if (saved == true && mounted) {
      await _loadData();
    }
  }

  Future<void> _openSetoran(Transaksi transaksi) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SetoranScreen(transaksi: transaksi),
      ),
    );
    if (saved == true && mounted) {
      await _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final hariIni = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Bakule'),
            Text(
              _formatTanggalHariIni(hariIni),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAmbilBarang,
        icon: const Icon(Icons.add),
        label: const Text('Catat Ambil Barang'),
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

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
        children: [
          _buildMetricsSection(),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Transaksi Hari Ini',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              Text(
                '${_transaksiHariIni.length} agen',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_transaksiHariIni.isEmpty)
            _buildEmptyState()
          else
            ...List.generate(_transaksiHariIni.length, (index) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildTransaksiCard(_transaksiHariIni[index]),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildMetricsSection() {
    final theme = Theme.of(context);
    return Column(
      children: [
        Card(
          margin: EdgeInsets.zero,
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: theme.colorScheme.onPrimary,
                  child: const Icon(Icons.payments_outlined),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Uang Masuk (SELESAI)',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatRupiah(_totalUangMasuk),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildMiniMetricCard(
                icon: Icons.shopping_bag_outlined,
                label: 'Total Produk Dibawa',
                value: '$_totalProdukDibawa pcs',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildMiniMetricCard(
                icon: Icons.inventory_outlined,
                label: 'Total Sisa Layak',
                value: '$_totalSisaLayak pcs',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMiniMetricCard({
    required IconData icon,
    required String label,
    required String value,
  }) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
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
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
        child: Column(
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 48,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: 10),
            Text(
              'Belum ada transaksi hari ini.',
              style: theme.textTheme.titleSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              'Tekan "+ Catat Ambil Barang" untuk mulai mencatat pembagian stok pagi.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransaksiCard(Transaksi transaksi) {
    final theme = Theme.of(context);
    final isSelesai = transaksi.isSelesai;
    final statusColor =
        isSelesai ? Colors.green.shade800 : Colors.orange.shade900;
    final statusBg = isSelesai
        ? Colors.green.withValues(alpha: 0.14)
        : Colors.orange.withValues(alpha: 0.15);

    final subtitle = isSelesai
        ? 'Dibawa ${transaksi.totalDibawa} • '
            'Terjual ${transaksi.totalTerjual} • '
            '${_formatRupiah(transaksi.totalWajibSetor)}'
        : 'Dibawa ${transaksi.totalDibawa} pcs • Ketuk untuk input setoran';

    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        onTap: () => _openSetoran(transaksi),
        leading: CircleAvatar(
          child: Text(
            transaksi.namaAgen.isNotEmpty
                ? transaksi.namaAgen[0].toUpperCase()
                : '?',
          ),
        ),
        title: Text(
          transaksi.namaAgen,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(subtitle),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: statusBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                transaksi.status.value,
                style: TextStyle(
                  color: statusColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (!isSelesai) ...[
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right),
            ],
          ],
        ),
      ),
    );
  }
}
