import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/agen.dart';
import '../models/item_transaksi.dart';
import '../models/produk.dart';
import '../models/transaksi.dart';
import '../services/local_db.dart';

class AmbilBarangScreen extends StatefulWidget {
  const AmbilBarangScreen({
    super.key,
    this.initialDate,
    this.transaksiToEdit,
  });

  final DateTime? initialDate;
  final Transaksi? transaksiToEdit;

  @override
  State<AmbilBarangScreen> createState() => _AmbilBarangScreenState();
}

class _AmbilBarangScreenState extends State<AmbilBarangScreen> {
  List<Agen> _agenList = [];
  List<Produk> _produkList = [];
  Map<int, String> _statusAgenPerTanggal = {};

  int? _selectedAgenId;
  DateTime _selectedTanggal = _normalizeDate(DateTime.now());
  final Map<int, bool> _selectedProduk = {};
  final Map<int, TextEditingController> _qtyControllers = {};

  bool _isLoading = true;
  bool _isLoadingStatusAgen = false;
  bool _isSaving = false;
  String? _errorMessage;
  int _statusRequestToken = 0;

  bool get _isEditMode => widget.transaksiToEdit != null;

  static DateTime _normalizeDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  @override
  void initState() {
    super.initState();
    final edit = widget.transaksiToEdit;
    if (edit != null) {
      _selectedTanggal = _normalizeDate(edit.tanggal);
      _selectedAgenId = edit.agenId;
    } else {
      _selectedTanggal = _normalizeDate(widget.initialDate ?? DateTime.now());
    }
    _loadData();
  }

  @override
  void dispose() {
    for (final controller in _qtyControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Map<int, String> _buildStatusAgenMap(List<Transaksi> transaksiList) {
    final map = <int, String>{};
    for (final trx in transaksiList) {
      final agenId = trx.agenId;
      if (agenId == null) continue;
      final existing = map[agenId];
      if (existing == StatusTransaksi.berjalan.value) continue;
      map[agenId] = trx.status.value;
    }
    return map;
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        LocalDb.instance.getAllAgen(),
        LocalDb.instance.getAllProduk(),
        LocalDb.instance.getTransaksiHariIni(acuan: _selectedTanggal),
      ]);
      if (!mounted) return;

      final agenList = results[0] as List<Agen>;
      final produkList = results[1] as List<Produk>;
      final transaksiList = results[2] as List<Transaksi>;
      final statusMap = _buildStatusAgenMap(transaksiList);

      for (final produk in produkList) {
        final id = produk.id;
        if (id != null) {
          _qtyControllers.putIfAbsent(id, () => TextEditingController());
        }
      }

      final edit = widget.transaksiToEdit;
      if (edit != null && _selectedProduk.isEmpty) {
        for (final item in edit.items) {
          final produkId = item.produkId;
          if (produkId != null && _qtyControllers.containsKey(produkId)) {
            _selectedProduk[produkId] = true;
            _qtyControllers[produkId]!.text = item.qtyBawa.toString();
          }
        }
      }

      setState(() {
        _agenList = agenList;
        _produkList = produkList;
        _statusAgenPerTanggal = statusMap;
        if (!_isEditMode && _selectedAgenId != null) {
          final agenAda = _agenList.any((a) => a.id == _selectedAgenId);
          final agenTersedia = !_statusAgenPerTanggal.containsKey(
            _selectedAgenId,
          );
          if (!agenAda || !agenTersedia) {
            _selectedAgenId = null;
          }
        }
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat data: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadStatusAgenUntukTanggal(DateTime tanggal) async {
    final token = ++_statusRequestToken;
    setState(() {
      _isLoadingStatusAgen = true;
    });

    try {
      final transaksiList = await LocalDb.instance.getTransaksiHariIni(
        acuan: tanggal,
      );
      if (!mounted || token != _statusRequestToken) return;

      final statusMap = _buildStatusAgenMap(transaksiList);
      setState(() {
        _statusAgenPerTanggal = statusMap;
        if (!_isEditMode &&
            _selectedAgenId != null &&
            _statusAgenPerTanggal.containsKey(_selectedAgenId)) {
          _selectedAgenId = null;
        }
        _isLoadingStatusAgen = false;
      });
    } catch (e) {
      if (!mounted || token != _statusRequestToken) return;
      setState(() {
        _isLoadingStatusAgen = false;
      });
      _showMessage('Gagal memuat status agen: $e', isError: true);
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

  int _parseQty(int produkId) {
    final raw = _qtyControllers[produkId]?.text.trim() ?? '';
    return int.tryParse(raw) ?? 0;
  }

  void _toggleProduk(int produkId, bool? checked) {
    final isSelected = checked ?? false;
    setState(() {
      _selectedProduk[produkId] = isSelected;
      if (isSelected && _parseQty(produkId) <= 0) {
        _qtyControllers[produkId]?.text = '1';
      }
    });
  }

  void _adjustQty(int produkId, int delta) {
    final current = _parseQty(produkId);
    final next = (current + delta).clamp(0, 99999);
    setState(() {
      _qtyControllers[produkId]?.text = next > 0 ? next.toString() : '';
      _selectedProduk[produkId] = next > 0;
    });
  }

  int get _jumlahProdukDipilih {
    var count = 0;
    for (final produk in _produkList) {
      final id = produk.id;
      if (id != null && (_selectedProduk[id] ?? false)) {
        count++;
      }
    }
    return count;
  }

  int get _totalQtyBawa {
    var total = 0;
    for (final produk in _produkList) {
      final id = produk.id;
      if (id != null && (_selectedProduk[id] ?? false)) {
        total += _parseQty(id);
      }
    }
    return total;
  }

  int get _estimasiNilaiBawa {
    var total = 0;
    for (final produk in _produkList) {
      final id = produk.id;
      if (id != null && (_selectedProduk[id] ?? false)) {
        total += _parseQty(id) * produk.hargaDasar;
      }
    }
    return total;
  }

  Future<void> _pickTanggal() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedTanggal,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    final nextTanggal = _normalizeDate(picked);
    if (nextTanggal == _selectedTanggal) return;
    setState(() {
      _selectedTanggal = nextTanggal;
    });
    await _loadStatusAgenUntukTanggal(nextTanggal);
  }

  Future<void> _showTambahAgenCepatDialog() async {
    final formData = await showDialog<({String nama, String? noHp})>(
      context: context,
      builder: (_) => const _TambahAgenCepatDialog(),
    );

    if (formData == null || !mounted) return;

    try {
      final newId = await LocalDb.instance.insertAgen(
        Agen(namaAgen: formData.nama, noHp: formData.noHp),
      );
      final updatedAgenList = await LocalDb.instance.getAllAgen();
      if (!mounted) return;
      setState(() {
        _agenList = updatedAgenList;
        _selectedAgenId = newId;
      });
      _showMessage('Agen "${formData.nama}" berhasil ditambahkan & dipilih.');
    } catch (e) {
      if (!mounted) return;
      _showMessage('Gagal menambah agen: $e', isError: true);
    }
  }

  Future<void> _simpanTransaksi() async {
    if (_selectedAgenId == null) {
      _showMessage('Pilih agen penjual terlebih dahulu.', isError: true);
      return;
    }

    if (!_isEditMode && _statusAgenPerTanggal.containsKey(_selectedAgenId)) {
      _showMessage(
        'Agen tersebut sudah memiliki transaksi pada tanggal ini.',
        isError: true,
      );
      return;
    }

    final selectedAgen = _agenList.firstWhere(
      (a) => a.id == _selectedAgenId,
      orElse: () => const Agen(namaAgen: ''),
    );
    if (selectedAgen.id == null) {
      _showMessage('Data agen tidak ditemukan.', isError: true);
      return;
    }

    final items = <ItemTransaksi>[];
    for (final produk in _produkList) {
      final id = produk.id;
      if (id == null || !(_selectedProduk[id] ?? false)) continue;

      final qtyBawa = _parseQty(id);
      if (qtyBawa <= 0) {
        _showMessage(
          'qty_bawa untuk "${produk.namaProduk}" harus lebih dari 0.',
          isError: true,
        );
        return;
      }

      items.add(ItemTransaksi.fromProduk(produk: produk, qtyBawa: qtyBawa));
    }

    if (items.isEmpty) {
      _showMessage('Pilih minimal 1 produk untuk dibawa.', isError: true);
      return;
    }

    setState(() => _isSaving = true);

    try {
      final edit = widget.transaksiToEdit;
      if (edit != null && edit.id != null) {
        await LocalDb.instance.updateItemsTransaksi(
          transaksiId: edit.id!,
          items: items,
        );
        if (!mounted) return;
        _showMessage('Barang bawaan ${edit.namaAgen} berhasil diperbarui.');
      } else {
        final transaksi = Transaksi(
          agenId: selectedAgen.id,
          namaAgen: selectedAgen.namaAgen,
          tanggal: _selectedTanggal,
          status: StatusTransaksi.berjalan,
          items: items,
        );
        await LocalDb.instance.insertTransaksi(transaksi);
        if (!mounted) return;
        _showMessage(
          'Transaksi ${selectedAgen.namaAgen} berhasil disimpan (BERJALAN).',
        );
      }
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showMessage('Gagal menyimpan transaksi: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditMode ? 'Edit Barang Bawaan' : 'Catat Ambil Barang'),
      ),
      body: _buildBody(),
      bottomNavigationBar: _isLoading || _errorMessage != null
          ? null
          : _buildBottomBar(),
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _buildAgenSection(),
        const SizedBox(height: 16),
        _buildTanggalSection(),
        const SizedBox(height: 20),
        _buildProdukSection(),
      ],
    );
  }

  Widget _buildAgenSection() {
    final theme = Theme.of(context);
    final dropdownKey = ValueKey(
      '${_selectedTanggal.toIso8601String()}-$_selectedAgenId-${_isEditMode ? 'edit' : 'new'}',
    );

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Agen Penjual',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (!_isEditMode)
                  TextButton.icon(
                    onPressed: _showTambahAgenCepatDialog,
                    icon: const Icon(Icons.person_add_alt_1, size: 18),
                    label: const Text('Tambah Agen Cepat'),
                  ),
              ],
            ),
            if (_isLoadingStatusAgen)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: LinearProgressIndicator(minHeight: 2),
              )
            else
              const SizedBox(height: 8),
            if (_agenList.isEmpty)
              Text(
                'Belum ada data agen. Tekan "Tambah Agen Cepat" untuk membuat agen baru.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              DropdownButtonFormField<int>(
                key: dropdownKey,
                initialValue: _selectedAgenId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: _isEditMode
                      ? 'Agen (Terkunci)'
                      : 'Pilih Agen',
                  border: const OutlineInputBorder(),
                ),
                items: _agenList.map((agen) {
                  final hasHp =
                      agen.noHp != null && agen.noHp!.trim().isNotEmpty;
                  final status = agen.id != null
                      ? _statusAgenPerTanggal[agen.id]
                      : null;
                  final isDisabled = !_isEditMode && status != null;

                  String label;
                  if (isDisabled) {
                    if (status == StatusTransaksi.berjalan.value) {
                      label = '${agen.namaAgen} — Agen sedang berjualan hari ini';
                    } else {
                      label = '${agen.namaAgen} — Sudah selesai hari ini';
                    }
                  } else {
                    label =
                        hasHp ? '${agen.namaAgen} (${agen.noHp})' : agen.namaAgen;
                  }

                  return DropdownMenuItem<int>(
                    value: agen.id,
                    enabled: !isDisabled,
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: isDisabled
                          ? TextStyle(color: theme.disabledColor)
                          : null,
                    ),
                  );
                }).toList(),
                onChanged: _isEditMode
                    ? null
                    : (value) {
                        setState(() {
                          _selectedAgenId = value;
                        });
                      },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTanggalSection() {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: const Icon(Icons.calendar_today_outlined),
        title: Text(
          _isEditMode ? 'Tanggal Transaksi (Terkunci)' : 'Tanggal Transaksi',
        ),
        subtitle: Text(_formatTanggalLabel(_selectedTanggal)),
        trailing: _isEditMode
            ? Icon(
                Icons.lock_outline,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              )
            : TextButton(
                onPressed: _pickTanggal,
                child: Text(
                  'Ubah',
                  style: TextStyle(color: theme.colorScheme.primary),
                ),
              ),
      ),
    );
  }

  Widget _buildProdukSection() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Pilih Produk & Jumlah Bawa',
                style: theme.textTheme.titleMedium,
              ),
            ),
            Text(
              '$_jumlahProdukDipilih dipilih',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_produkList.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Belum ada data produk. Tambahkan produk terlebih dahulu di tab Master Data.',
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ...List.generate(_produkList.length, (index) {
            final produk = _produkList[index];
            final produkId = produk.id;
            if (produkId == null) return const SizedBox.shrink();

            final isSelected = _selectedProduk[produkId] ?? false;
            final controller = _qtyControllers[produkId]!;

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: isSelected
                      ? BorderSide(color: theme.colorScheme.primary, width: 1.5)
                      : BorderSide.none,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  child: Column(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _toggleProduk(produkId, !isSelected),
                        child: Row(
                          children: [
                            Checkbox(
                              value: isSelected,
                              onChanged: (checked) =>
                                  _toggleProduk(produkId, checked),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    produk.namaProduk,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  Text(
                                    _formatRupiah(produk.hargaDasar),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isSelected)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
                          child: Row(
                            children: [
                              const Text('Qty bawa:'),
                              const Spacer(),
                              IconButton.outlined(
                                onPressed: () => _adjustQty(produkId, -1),
                                icon: const Icon(Icons.remove, size: 18),
                                visualDensity: VisualDensity.compact,
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 76,
                                child: TextField(
                                  controller: controller,
                                  textAlign: TextAlign.center,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 10,
                                    ),
                                    border: OutlineInputBorder(),
                                    hintText: '0',
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.outlined(
                                onPressed: () => _adjustQty(produkId, 1),
                                icon: const Icon(Icons.add, size: 18),
                                visualDensity: VisualDensity.compact,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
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
                  'Total bawa: $_totalQtyBawa pcs',
                  style: theme.textTheme.bodyMedium,
                ),
                Text(
                  'Nilai: ${_formatRupiah(_estimasiNilaiBawa)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isSaving ? null : _simpanTransaksi,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(
                  _isSaving
                      ? 'Menyimpan...'
                      : _isEditMode
                      ? 'Simpan Perubahan'
                      : 'Simpan (Status BERJALAN)',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TambahAgenCepatDialog extends StatefulWidget {
  const _TambahAgenCepatDialog();

  @override
  State<_TambahAgenCepatDialog> createState() => _TambahAgenCepatDialogState();
}

class _TambahAgenCepatDialogState extends State<_TambahAgenCepatDialog> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _hpController = TextEditingController();

  @override
  void dispose() {
    _namaController.dispose();
    _hpController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final nama = _namaController.text.trim();
    final hpRaw = _hpController.text.trim();
    final noHp = hpRaw.isEmpty ? null : hpRaw;
    if (!mounted) return;
    Navigator.of(context).pop((nama: nama, noHp: noHp));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tambah Agen Cepat'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _namaController,
              decoration: const InputDecoration(
                labelText: 'Nama Agen',
                hintText: 'Pak Budi',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofocus: true,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nama agen wajib diisi';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _hpController,
              decoration: const InputDecoration(
                labelText: 'No. HP (Opsional)',
                hintText: '08123456789',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Simpan')),
      ],
    );
  }
}
