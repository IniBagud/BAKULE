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
      title: 'BAKULE',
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
  static DateTime _normalizeDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  DateTime _selectedDate = _normalizeDate(DateTime.now());
  List<Transaksi> _transaksiList = [];
  bool _isLoading = true;
  String? _errorMessage;

  bool get _isToday {
    final today = _normalizeDate(DateTime.now());
    return _selectedDate.year == today.year &&
        _selectedDate.month == today.month &&
        _selectedDate.day == today.day;
  }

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
      final list = await LocalDb.instance.getTransaksiHariIni(
        acuan: _selectedDate,
      );
      if (!mounted) return;
      setState(() {
        _transaksiList = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat data transaksi: $e';
        _isLoading = false;
      });
    }
  }

  void _ubahTanggal(DateTime tanggalBaru) {
    final normal = _normalizeDate(tanggalBaru);
    if (normal.year == _selectedDate.year &&
        normal.month == _selectedDate.month &&
        normal.day == _selectedDate.day) {
      return;
    }
    _selectedDate = normal;
    _loadData();
  }

  Future<void> _pickTanggal() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    _ubahTanggal(picked);
  }

  int get _totalUangMasuk => _transaksiList
      .where((trx) => trx.isSelesai)
      .fold(0, (sum, trx) => sum + trx.totalWajibSetor);

  int get _totalProdukDibawa =>
      _transaksiList.fold(0, (sum, trx) => sum + trx.totalDibawa);

  int get _totalSisaLayak => _transaksiList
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

  String _formatTanggalLengkap(DateTime date) {
    const namaHari = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    return '${namaHari[date.weekday - 1]}, ${_formatTanggalPendek(date)}';
  }

  Future<void> _openAmbilBarang() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AmbilBarangScreen(initialDate: _selectedDate),
      ),
    );
    if (saved == true && mounted) {
      await _loadData();
    }
  }

  Future<void> _openSetoran(Transaksi transaksi) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => SetoranScreen(transaksi: transaksi)),
    );
    if (saved == true && mounted) {
      await _loadData();
    }
  }

  Widget _buildDateSelectorBar() {
    final theme = Theme.of(context);
    final isToday = _isToday;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => _ubahTanggal(
              DateTime(
                _selectedDate.year,
                _selectedDate.month,
                _selectedDate.day - 1,
              ),
            ),
            icon: const Icon(Icons.chevron_left),
            tooltip: 'Mundur 1 hari',
            visualDensity: VisualDensity.compact,
          ),
          Expanded(
            child: InkWell(
              onTap: _pickTanggal,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _formatTanggalLengkap(_selectedDate),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!isToday)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: ActionChip(
                label: const Text('Hari Ini'),
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                labelStyle: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
                onPressed: () => _ubahTanggal(DateTime.now()),
              ),
            ),
          IconButton(
            onPressed: () => _ubahTanggal(
              DateTime(
                _selectedDate.year,
                _selectedDate.month,
                _selectedDate.day + 1,
              ),
            ),
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Maju 1 hari',
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('BAKULE')),
      body: Column(
        children: [
          _buildDateSelectorBar(),
          Expanded(child: _buildBody()),
        ],
      ),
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

    final sectionTitle = _isToday
        ? 'Transaksi Hari Ini'
        : 'Transaksi ${_formatTanggalPendek(_selectedDate)}';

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
                sectionTitle,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              Text(
                '${_transaksiList.length} agen',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_transaksiList.isEmpty)
            _buildEmptyState()
          else
            ...List.generate(_transaksiList.length, (index) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildTransaksiCard(_transaksiList[index]),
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
                        'Total Uang Masuk',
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
    final emptyTitle = _isToday
        ? 'Belum ada transaksi hari ini.'
        : 'Belum ada transaksi pada ${_formatTanggalPendek(_selectedDate)}.';
    final emptySubtitle = _isToday
        ? 'Tekan "+ Catat Ambil Barang" untuk mulai mencatat pembagian stok pagi.'
        : 'Tekan "+ Catat Ambil Barang" untuk mencatat transaksi di tanggal ini.';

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
              emptyTitle,
              style: theme.textTheme.titleSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              emptySubtitle,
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
    final statusColor = isSelesai
        ? Colors.green.shade800
        : Colors.orange.shade900;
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
