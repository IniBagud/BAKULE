import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/item_transaksi.dart';
import '../models/transaksi.dart';
import '../services/local_db.dart';
import 'ambil_barang_screen.dart';

class SetoranScreen extends StatefulWidget {
  const SetoranScreen({
    super.key,
    required this.transaksi,
  });

  final Transaksi transaksi;

  @override
  State<SetoranScreen> createState() => _SetoranScreenState();
}

class _ItemControllers {
  _ItemControllers({
    required this.terjual,
    required this.sisaLayak,
    required this.sisaRusak,
  });

  final TextEditingController terjual;
  final TextEditingController sisaLayak;
  final TextEditingController sisaRusak;

  void dispose() {
    terjual.dispose();
    sisaLayak.dispose();
    sisaRusak.dispose();
  }
}

class _SetoranScreenState extends State<SetoranScreen> {
  late Transaksi _transaksi;
  late List<ItemTransaksi> _items;
  late List<_ItemControllers> _controllers;
  bool _isSaving = false;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    _transaksi = widget.transaksi;
    _items = List<ItemTransaksi>.from(_transaksi.items);
    _controllers = _createControllers(_items);
  }

  List<_ItemControllers> _createControllers(List<ItemTransaksi> items) {
    return items.map((item) {
      return _ItemControllers(
        terjual: TextEditingController(
          text: item.qtyTerjual > 0 ? item.qtyTerjual.toString() : '',
        ),
        sisaLayak: TextEditingController(
          text: item.qtySisaLayak > 0 ? item.qtySisaLayak.toString() : '',
        ),
        sisaRusak: TextEditingController(
          text: item.qtySisaRusak > 0 ? item.qtySisaRusak.toString() : '',
        ),
      );
    }).toList();
  }

  void _disposeControllers() {
    for (final c in _controllers) {
      c.dispose();
    }
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  Future<void> _openEditBarang() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AmbilBarangScreen(transaksiToEdit: _transaksi),
      ),
    );
    if (saved != true || !mounted) return;

    final transaksiId = _transaksi.id;
    if (transaksiId == null) return;

    try {
      final updated = await LocalDb.instance.getTransaksiById(transaksiId);
      if (!mounted || updated == null) return;
      final newItems = List<ItemTransaksi>.from(updated.items);
      final newControllers = _createControllers(newItems);
      final oldControllers = _controllers;
      setState(() {
        _transaksi = updated;
        _items = newItems;
        _controllers = newControllers;
        _hasChanges = true;
      });
      for (final c in oldControllers) {
        c.dispose();
      }
    } catch (e) {
      if (!mounted) return;
      _showMessage('Gagal memuat ulang transaksi: $e', isError: true);
    }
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

  String _formatTanggalLabel(DateTime date) {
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

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  int _parseQty(TextEditingController controller) {
    final raw = controller.text.trim();
    return int.tryParse(raw) ?? 0;
  }

  ItemTransaksi _buildUpdatedItem(int index) {
    final item = _items[index];
    final c = _controllers[index];
    return item.copyWith(
      qtyTerjual: _parseQty(c.terjual),
      qtySisaLayak: _parseQty(c.sisaLayak),
      qtySisaRusak: _parseQty(c.sisaRusak),
    );
  }

  List<ItemTransaksi> get _updatedItems =>
      List.generate(_items.length, _buildUpdatedItem);

  bool get _canEdit =>
      _transaksi.id != null &&
      _transaksi.isBerjalan &&
      _items.isNotEmpty;

  int get _totalDibawa =>
      _items.fold(0, (sum, item) => sum + item.qtyBawa);

  int get _totalTerjual =>
      _updatedItems.fold(0, (sum, item) => sum + item.qtyTerjual);

  int get _totalSisaLayak =>
      _updatedItems.fold(0, (sum, item) => sum + item.qtySisaLayak);

  int get _totalSisaRusak =>
      _updatedItems.fold(0, (sum, item) => sum + item.qtySisaRusak);

  int get _totalWajibSetor =>
      _updatedItems.fold(0, (sum, item) => sum + item.subtotalSetor);

  int get _jumlahItemBelumValid =>
      _updatedItems.where((item) => !item.isLaporanValid).length;

  bool get _isAllValid => _items.isNotEmpty && _jumlahItemBelumValid == 0;

  Future<void> _simpanSetoran() async {
    final transaksiId = _transaksi.id;
    if (transaksiId == null) {
      _showMessage('ID transaksi tidak ditemukan.', isError: true);
      return;
    }
    if (!_transaksi.isBerjalan) {
      _showMessage('Transaksi ini sudah berstatus SELESAI.', isError: true);
      return;
    }

    final updatedItems = _updatedItems;
    for (final item in updatedItems) {
      if (!item.isLaporanValid) {
        _showMessage(
          'Validasi gagal untuk "${item.namaProduk}": '
          'terjual + layak + rusak (${item.totalTerhitung}) '
          'harus sama dengan bawa (${item.qtyBawa}).',
          isError: true,
        );
        return;
      }
    }

    setState(() => _isSaving = true);

    try {
      await LocalDb.instance.simpanLaporanSetoran(
        transaksiId: transaksiId,
        items: updatedItems,
      );
      if (!mounted) return;
      _showMessage(
        'Setoran ${_transaksi.namaAgen} selesai disimpan '
        '(${_formatRupiah(_totalWajibSetor)}).',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showMessage('Gagal menyimpan setoran: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final transaksi = _transaksi;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.of(context).pop(_hasChanges);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Laporan Setoran'),
        ),
        body: _items.isEmpty
            ? const Center(
                child: Text('Transaksi tidak memiliki item produk.'),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  _buildHeaderCard(transaksi),
                  if (!transaksi.isBerjalan) ...[
                    const SizedBox(height: 12),
                    _buildSelesaiBanner(),
                  ],
                  const SizedBox(height: 16),
                  ...List.generate(_items.length, _buildItemCard),
                ],
              ),
        bottomNavigationBar: _items.isEmpty ? null : _buildBottomBar(),
      ),
    );
  }

  Widget _buildHeaderCard(Transaksi transaksi) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              child: Text(
                transaksi.namaAgen.isNotEmpty
                    ? transaksi.namaAgen[0].toUpperCase()
                    : '?',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    transaksi.namaAgen,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _formatTanggalLabel(transaksi.tanggal),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (transaksi.isBerjalan) ...[
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 20),
                tooltip: 'Edit Barang',
                visualDensity: VisualDensity.compact,
                onPressed: _openEditBarang,
              ),
              const SizedBox(width: 2),
            ],
            Chip(
              label: Text(transaksi.status.value),
              backgroundColor: transaksi.isSelesai
                  ? Colors.green.withValues(alpha: 0.15)
                  : Colors.orange.withValues(alpha: 0.15),
              labelStyle: TextStyle(
                color: transaksi.isSelesai
                    ? Colors.green.shade800
                    : Colors.orange.shade900,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
              side: BorderSide.none,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelesaiBanner() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, color: Colors.green.shade800),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Transaksi ini sudah berstatus SELESAI dan ditampilkan hanya untuk dibaca.',
              style: TextStyle(color: Colors.green.shade900),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemCard(int index) {
    final theme = Theme.of(context);
    final updated = _buildUpdatedItem(index);
    final c = _controllers[index];
    final selisih = updated.totalTerhitung - updated.qtyBawa;
    final isValid = updated.isLaporanValid;

    final statusColor =
        isValid ? Colors.green.shade700 : theme.colorScheme.error;
    final statusText = isValid
        ? 'Sesuai (${updated.totalTerhitung}/${updated.qtyBawa})'
        : selisih < 0
            ? 'Kurang ${-selisih} (${updated.totalTerhitung}/${updated.qtyBawa})'
            : 'Lebih $selisih (${updated.totalTerhitung}/${updated.qtyBawa})';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isValid
                ? Colors.green.withValues(alpha: 0.5)
                : theme.colorScheme.error.withValues(alpha: 0.4),
            width: 1.2,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          updated.namaProduk,
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_formatRupiah(updated.hargaDasar)} • Bawa: ${updated.qtyBawa}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _formatRupiah(updated.subtotalSetor),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildQtyField(
                      label: 'Terjual',
                      controller: c.terjual,
                      enabled: _canEdit,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildQtyField(
                      label: 'Sisa Layak',
                      controller: c.sisaLayak,
                      enabled: _canEdit,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildQtyField(
                      label: 'Sisa Rusak',
                      controller: c.sisaRusak,
                      enabled: _canEdit,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    isValid ? Icons.check_circle : Icons.error_outline,
                    size: 16,
                    color: statusColor,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    statusText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQtyField({
    required String label,
    required TextEditingController controller,
    required bool enabled,
  }) {
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: label,
        hintText: '0',
        isDense: true,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      ),
      onChanged: (_) => setState(() {}),
    );
  }

  Widget _buildBottomBar() {
    final theme = Theme.of(context);
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Bawa $_totalDibawa • Laku $_totalTerjual • '
                  'Layak $_totalSisaLayak • Rusak $_totalSisaRusak',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total Wajib Setor',
                  style: theme.textTheme.titleMedium,
                ),
                Text(
                  _formatRupiah(_totalWajibSetor),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            if (_canEdit) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: (_isSaving || !_isAllValid) ? null : _simpanSetoran,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_circle_outline),
                  label: Text(
                    _isSaving
                        ? 'Menyimpan...'
                        : _isAllValid
                            ? 'Simpan & Tandai SELESAI'
                            : '$_jumlahItemBelumValid item belum sesuai',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
