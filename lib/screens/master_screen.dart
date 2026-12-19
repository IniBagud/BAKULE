import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/agen.dart';
import '../models/produk.dart';
import '../services/local_db.dart';

class MasterScreen extends StatefulWidget {
  const MasterScreen({super.key});

  @override
  State<MasterScreen> createState() => _MasterScreenState();
}

class _MasterScreenState extends State<MasterScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  List<Produk> _produkList = [];
  List<Agen> _agenList = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_onTabChanged);
    _loadData();
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_onTabChanged)
      ..dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (!_tabController.indexIsChanging) {
      setState(() {});
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        LocalDb.instance.getAllProduk(),
        LocalDb.instance.getAllAgen(),
      ]);
      if (!mounted) return;
      setState(() {
        _produkList = results[0] as List<Produk>;
        _agenList = results[1] as List<Agen>;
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

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  Future<void> _showProdukDialog({Produk? produk}) async {
    final isEdit = produk != null;
    final formData = await showDialog<({String nama, int harga})>(
      context: context,
      builder: (_) => _ProdukFormDialog(produk: produk),
    );

    if (formData == null || !mounted) return;

    try {
      if (isEdit) {
        await LocalDb.instance.updateProduk(
          produk.copyWith(namaProduk: formData.nama, hargaDasar: formData.harga),
        );
        if (!mounted) return;
        _showMessage('Produk "${formData.nama}" berhasil diperbarui.');
      } else {
        await LocalDb.instance.insertProduk(
          Produk(namaProduk: formData.nama, hargaDasar: formData.harga),
        );
        if (!mounted) return;
        _showMessage('Produk "${formData.nama}" berhasil ditambahkan.');
      }
      await _loadData();
    } catch (e) {
      if (!mounted) return;
      _showMessage('Gagal menyimpan produk: $e', isError: true);
    }
  }

  Future<void> _confirmDeleteProduk(Produk produk) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Produk'),
          content: Text(
            'Yakin ingin menghapus "${produk.namaProduk}"? '
            'Riwayat transaksi lama tetap aman karena menyimpan snapshot harga.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || produk.id == null) return;

    try {
      await LocalDb.instance.deleteProduk(produk.id!);
      _showMessage('Produk "${produk.namaProduk}" berhasil dihapus.');
      await _loadData();
    } catch (e) {
      _showMessage('Gagal menghapus produk: $e', isError: true);
    }
  }

  Future<void> _showAgenDialog({Agen? agen}) async {
    final isEdit = agen != null;
    final formData = await showDialog<({String nama, String? noHp})>(
      context: context,
      builder: (_) => _AgenFormDialog(agen: agen),
    );

    if (formData == null || !mounted) return;

    try {
      if (isEdit) {
        await LocalDb.instance.updateAgen(
          agen.copyWith(
            namaAgen: formData.nama,
            noHp: formData.noHp,
            clearNoHp: formData.noHp == null,
          ),
        );
        if (!mounted) return;
        _showMessage('Agen "${formData.nama}" berhasil diperbarui.');
      } else {
        await LocalDb.instance.insertAgen(
          Agen(namaAgen: formData.nama, noHp: formData.noHp),
        );
        if (!mounted) return;
        _showMessage('Agen "${formData.nama}" berhasil ditambahkan.');
      }
      await _loadData();
    } catch (e) {
      if (!mounted) return;
      _showMessage('Gagal menyimpan agen: $e', isError: true);
    }
  }

  Future<void> _confirmDeleteAgen(Agen agen) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Agen'),
          content: Text('Yakin ingin menghapus "${agen.namaAgen}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || agen.id == null) return;

    try {
      await LocalDb.instance.deleteAgen(agen.id!);
      _showMessage('Agen "${agen.namaAgen}" berhasil dihapus.');
      await _loadData();
    } catch (e) {
      _showMessage('Gagal menghapus agen: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isProdukTab = _tabController.index == 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Master Data'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.fastfood_outlined), text: 'Produk'),
            Tab(icon: Icon(Icons.people_outline), text: 'Agen'),
          ],
        ),
      ),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: isProdukTab ? () => _showProdukDialog() : () => _showAgenDialog(),
        icon: const Icon(Icons.add),
        label: Text(isProdukTab ? 'Tambah Produk' : 'Tambah Agen'),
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

    return TabBarView(
      controller: _tabController,
      children: [
        _buildProdukTab(),
        _buildAgenTab(),
      ],
    );
  }

  Widget _buildProdukTab() {
    if (_produkList.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 120),
            Icon(Icons.fastfood_outlined, size: 56, color: Colors.grey),
            SizedBox(height: 12),
            Center(
              child: Text(
                'Belum ada data produk.\nTekan "Tambah Produk" untuk mulai.',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        itemCount: _produkList.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final produk = _produkList[index];
          return Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: CircleAvatar(
                child: Text(
                  produk.namaProduk.isNotEmpty
                      ? produk.namaProduk[0].toUpperCase()
                      : '?',
                ),
              ),
              title: Text(produk.namaProduk),
              subtitle: Text('Harga dasar: ${_formatRupiah(produk.hargaDasar)}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: 'Edit produk',
                    onPressed: () => _showProdukDialog(produk: produk),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Hapus produk',
                    onPressed: () => _confirmDeleteProduk(produk),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAgenTab() {
    if (_agenList.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 120),
            Icon(Icons.people_outline, size: 56, color: Colors.grey),
            SizedBox(height: 12),
            Center(
              child: Text(
                'Belum ada data agen.\nTekan "Tambah Agen" untuk mulai.',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        itemCount: _agenList.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final agen = _agenList[index];
          final hasHp = agen.noHp != null && agen.noHp!.trim().isNotEmpty;
          return Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: CircleAvatar(
                child: Text(
                  agen.namaAgen.isNotEmpty
                      ? agen.namaAgen[0].toUpperCase()
                      : '?',
                ),
              ),
              title: Text(agen.namaAgen),
              subtitle: Text(hasHp ? agen.noHp! : 'No. HP belum diisi'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: 'Edit agen',
                    onPressed: () => _showAgenDialog(agen: agen),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Hapus agen',
                    onPressed: () => _confirmDeleteAgen(agen),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ProdukFormDialog extends StatefulWidget {
  const _ProdukFormDialog({this.produk});

  final Produk? produk;

  @override
  State<_ProdukFormDialog> createState() => _ProdukFormDialogState();
}

class _ProdukFormDialogState extends State<_ProdukFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;
  late final TextEditingController _hargaController;

  @override
  void initState() {
    super.initState();
    _namaController = TextEditingController(
      text: widget.produk?.namaProduk ?? '',
    );
    _hargaController = TextEditingController(
      text: widget.produk != null ? widget.produk!.hargaDasar.toString() : '',
    );
  }

  @override
  void dispose() {
    _namaController.dispose();
    _hargaController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final nama = _namaController.text.trim();
    final harga = int.parse(_hargaController.text.trim());
    if (!mounted) return;
    Navigator.of(context).pop((nama: nama, harga: harga));
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.produk != null;
    return AlertDialog(
      title: Text(isEdit ? 'Edit Produk' : 'Tambah Produk'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _namaController,
              decoration: const InputDecoration(
                labelText: 'Nama Produk',
                hintText: 'Mis. Risoles Mayo',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nama produk wajib diisi';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _hargaController,
              decoration: const InputDecoration(
                labelText: 'Harga Dasar (Rp)',
                hintText: 'Mis. 3000',
                prefixText: 'Rp ',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Harga dasar wajib diisi';
                }
                final parsed = int.tryParse(value.trim());
                if (parsed == null || parsed < 0) {
                  return 'Harga dasar tidak valid';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _AgenFormDialog extends StatefulWidget {
  const _AgenFormDialog({this.agen});

  final Agen? agen;

  @override
  State<_AgenFormDialog> createState() => _AgenFormDialogState();
}

class _AgenFormDialogState extends State<_AgenFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;
  late final TextEditingController _hpController;

  @override
  void initState() {
    super.initState();
    _namaController = TextEditingController(
      text: widget.agen?.namaAgen ?? '',
    );
    _hpController = TextEditingController(
      text: widget.agen?.noHp ?? '',
    );
  }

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
    final isEdit = widget.agen != null;
    return AlertDialog(
      title: Text(isEdit ? 'Edit Agen' : 'Tambah Agen'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _namaController,
              decoration: const InputDecoration(
                labelText: 'Nama Agen',
                hintText: 'Mis. Bu Siti',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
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
                hintText: 'Mis. 08123456789',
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
        FilledButton(
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
