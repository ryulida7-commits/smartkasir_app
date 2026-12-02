// Layar Transaksi Kasir POS & Keranjang Belanja Dinamis SmartKasir
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/database_helper.dart';
import '../models/produk.dart';
import '../models/pelanggan.dart';
import '../models/cart_item.dart';
import '../models/transaksi.dart';

class TransaksiPosPage extends StatefulWidget {
  const TransaksiPosPage({super.key});

  @override
  State<TransaksiPosPage> createState() => _TransaksiPosPageState();
}

class _TransaksiPosPageState extends State<TransaksiPosPage> {
  static const Color _navy = Color(0xFF1E3A8A);

  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  // Sesi kasir & pelanggan
  int _activeCashierId = 1;
  String _activeCashierName = 'Ahmad Kasir';
  List<Pelanggan> _daftarPelanggan = [];
  int? _idPelangganTerpilih; // null = pelanggan umum

  Pelanggan? get _pelangganTerpilih {
    for (final p in _daftarPelanggan) {
      if (p.id == _idPelangganTerpilih) return p;
    }
    return null;
  }

  // Filter kategori & pencarian
  int _kategoriTerpilih = 0;
  final List<String> _kategoriList = ['Semua', 'Makanan', 'Minuman', 'Snack'];
  final _searchController = TextEditingController();
  String _keywordPencarian = '';

  late Future<List<Produk>> _produkFuture;

  // Keranjang belanja (in-memory): kunci = id produk
  final Map<int, CartItem> _cart = {};

  int get _totalItemCart =>
      _cart.values.fold(0, (sum, item) => sum + item.kuantiti);
  double get _totalBelanjaCart =>
      _cart.values.fold(0.0, (sum, item) => sum + item.subtotal);

  @override
  void initState() {
    super.initState();
    _muatSesiKasirDanPelanggan();
    _muatKatalogProduk();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _muatSesiKasirDanPelanggan() async {
    final prefs = await SharedPreferences.getInstance();
    final pelangganList = await DatabaseHelper.instance.getAllPelanggan();
    if (!mounted) return;
    setState(() {
      _activeCashierId = prefs.getInt('id_kasir_aktif') ?? 1;
      _activeCashierName = prefs.getString('nama_kasir_aktif') ?? 'Ahmad Kasir';
      _daftarPelanggan = pelangganList;
    });
  }

  void _muatKatalogProduk() {
    setState(() {
      if (_keywordPencarian.isNotEmpty) {
        _produkFuture = DatabaseHelper.instance.searchProduk(_keywordPencarian);
      } else {
        _produkFuture = DatabaseHelper.instance.getProdukByKategori(
          _kategoriList[_kategoriTerpilih],
        );
      }
    });
  }

  void _tampilkanPesan(String pesan, Color warna) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(pesan),
        backgroundColor: warna,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // Tambah produk ke keranjang (dengan boundary check stok)
  void _tambahKeCart(Produk produk) {
    if (produk.stok <= 0) {
      _tampilkanPesan('Stok ${produk.nama} habis!', Colors.red.shade700);
      return;
    }
    final id = produk.id!;
    setState(() {
      final item = _cart[id];
      if (item != null) {
        if (!item.tambahKuantiti()) {
          _tampilkanPesan(
            'Stok tidak mencukupi! Sisa stok ${produk.nama}: ${produk.stok}',
            Colors.orange.shade800,
          );
        }
      } else {
        _cart[id] = CartItem(produk: produk, kuantiti: 1);
      }
    });
  }

  void _kurangiDariCart(int idProduk) {
    setState(() {
      final item = _cart[idProduk];
      if (item == null) return;
      if (item.kuantiti > 1) {
        item.kurangiKuantiti();
      } else {
        _cart.remove(idProduk);
      }
    });
  }

  void _hapusItemCart(int idProduk) {
    setState(() => _cart.remove(idProduk));
  }

  void _resetCart() {
    setState(() {
      _cart.clear();
      _idPelangganTerpilih = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Transaksi Kasir POS'),
        centerTitle: true,
        actions: [
          if (_cart.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Kosongkan Keranjang',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Kosongkan Keranjang?'),
                    content: const Text(
                      'Seluruh barang belanjaan di keranjang akan dihapus.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Batal'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _resetCart();
                        },
                        child: const Text(
                          'Kosongkan',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
      body: Column(
        children: [
          _buildBilahSesi(),
          _buildPencarian(),
          _buildFilterKategori(),
          const SizedBox(height: 8),
          Expanded(child: _buildGridProduk()),
        ],
      ),
      bottomSheet: _cart.isEmpty ? null : _buildBilahKeranjang(),
    );
  }

  // 1. Info kasir & pilihan pelanggan
  Widget _buildBilahSesi() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: _navy.withValues(alpha: 0.1),
                  child: const Icon(
                    Icons.badge_outlined,
                    size: 18,
                    color: _navy,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Kasir Bertugas:',
                        style: TextStyle(fontSize: 10, color: Colors.grey),
                      ),
                      Text(
                        _activeCashierName,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: _navy,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int?>(
                  value: _idPelangganTerpilih,
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text(
                        'Pelanggan Umum',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    ..._daftarPelanggan.map(
                      (p) => DropdownMenuItem<int?>(
                        value: p.id,
                        child: Text(
                          p.namaPelanggan,
                          style: const TextStyle(fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (val) => setState(() => _idPelangganTerpilih = val),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 2. Kotak pencarian
  Widget _buildPencarian() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Cari nama barang...',
          prefixIcon: const Icon(Icons.search, size: 20, color: _navy),
          suffixIcon: _keywordPencarian.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    _keywordPencarian = '';
                    _muatKatalogProduk();
                  },
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
        ),
        onChanged: (val) {
          _keywordPencarian = val;
          _muatKatalogProduk();
        },
      ),
    );
  }

  // 3. Filter kategori
  Widget _buildFilterKategori() {
    return SizedBox(
      height: 38,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _kategoriList.length,
        itemBuilder: (context, index) {
          final isSelected = _kategoriTerpilih == index;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(_kategoriList[index]),
              selected: isSelected,
              selectedColor: _navy,
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : Colors.black87,
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
              onSelected: (selected) {
                if (selected) {
                  _kategoriTerpilih = index;
                  _searchController.clear();
                  _keywordPencarian = '';
                  _muatKatalogProduk();
                }
              },
            ),
          );
        },
      ),
    );
  }

  // 4. Grid katalog produk
  Widget _buildGridProduk() {
    return FutureBuilder<List<Produk>>(
      future: _produkFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Terjadi kesalahan: ${snapshot.error}'));
        }
        final produkList = snapshot.data ?? [];
        if (produkList.isEmpty) {
          return const Center(child: Text('Katalog barang kosong'));
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 260,
            mainAxisExtent: 150,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemCount: produkList.length,
          itemBuilder: (context, index) {
            final p = produkList[index];
            final inCartQty = _cart[p.id]?.kuantiti ?? 0;
            final habis = p.stok <= 0;
            return Card(
              elevation: 1,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: inCartQty > 0 ? _navy : Colors.transparent,
                  width: inCartQty > 0 ? 1.5 : 0,
                ),
              ),
              child: InkWell(
                onTap: habis ? null : () => _tambahKeCart(p),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              p.kategori,
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.blue.shade900,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (inCartQty > 0)
                            CircleAvatar(
                              radius: 11,
                              backgroundColor: _navy,
                              child: Text(
                                '$inCartQty',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        p.nama,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const Spacer(),
                      Text(
                        _currency.format(p.hargaJual),
                        style: const TextStyle(
                          color: _navy,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            habis
                                ? Icons.cancel_outlined
                                : Icons.inventory_2_outlined,
                            size: 12,
                            color: habis
                                ? Colors.red
                                : (p.stok <= 5 ? Colors.orange : Colors.green),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            habis ? 'Stok Habis' : 'Stok: ${p.stok}',
                            style: TextStyle(
                              fontSize: 10,
                              color: habis ? Colors.red : Colors.grey.shade700,
                              fontWeight:
                                  habis ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // 5. Bilah keranjang melayang di bawah
  Widget _buildBilahKeranjang() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$_totalItemCart item dipilih',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
                Text(
                  _currency.format(_totalBelanjaCart),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: _navy,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: _navy,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(Icons.shopping_cart_checkout, size: 20),
            label: const Text(
              'Bayar',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            onPressed: _tampilkanLembarKeranjang,
          ),
        ],
      ),
    );
  }

  // Bottom sheet rincian keranjang
  void _tampilkanLembarKeranjang() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final items = _cart.values.toList();
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                top: 16,
                left: 16,
                right: 16,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.shopping_cart_outlined,
                              color: _navy,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Keranjang Belanja ($_totalItemCart Item)',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(sheetContext),
                        ),
                      ],
                    ),
                    const Divider(),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.produk.nama,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        '${_currency.format(item.produk.hargaJual)} x ${item.kuantiti}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey,
                                        ),
                                      ),
                                      Text(
                                        _currency.format(item.subtotal),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: _navy,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.remove_circle_outline,
                                    color: Colors.red,
                                  ),
                                  onPressed: () {
                                    _kurangiDariCart(item.produk.id!);
                                    if (_cart.isEmpty) {
                                      Navigator.pop(sheetContext);
                                    } else {
                                      setModalState(() {});
                                    }
                                  },
                                ),
                                Text(
                                  '${item.kuantiti}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.add_circle_outline,
                                    color: _navy,
                                  ),
                                  onPressed: () {
                                    _tambahKeCart(item.produk);
                                    setModalState(() {});
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: Colors.grey,
                                    size: 20,
                                  ),
                                  tooltip: 'Hapus Item',
                                  onPressed: () {
                                    _hapusItemCart(item.produk.id!);
                                    if (_cart.isEmpty) {
                                      Navigator.pop(sheetContext);
                                    } else {
                                      setModalState(() {});
                                    }
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Tagihan:',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          _currency.format(_totalBelanjaCart),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: _navy,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _navy,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          _tampilkanDialogPembayaran();
                        },
                        child: const Text(
                          'Lanjut ke Pembayaran',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // Dialog pembayaran: metode bayar + hitung kembalian
  void _tampilkanDialogPembayaran() {
    final bayarController = TextEditingController();
    double nominalBayar = 0.0;
    String metode = 'TUNAI';
    final total = _totalBelanjaCart;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final kembali = nominalBayar - total;
            final isLunas = nominalBayar >= total;

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text(
                'Pembayaran Transaksi',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _navy.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Pembayaran:',
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                          Text(
                            _currency.format(total),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: _navy,
                            ),
                          ),
                          Text(
                            'Pelanggan: ${_pelangganTerpilih?.namaPelanggan ?? "Pelanggan Umum"}',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: ['TUNAI', 'QRIS', 'TRANSFER'].map((m) {
                        final sel = metode == m;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: ChoiceChip(
                              label: Text(
                                m,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: sel ? Colors.white : Colors.black87,
                                ),
                              ),
                              selected: sel,
                              selectedColor: _navy,
                              showCheckmark: false,
                              onSelected: (val) {
                                if (!val) return;
                                setDialogState(() {
                                  metode = m;
                                  if (m != 'TUNAI') {
                                    // QRIS/Transfer: nominal pas
                                    nominalBayar = total;
                                    bayarController.text =
                                        total.toInt().toString();
                                  }
                                });
                              },
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: bayarController,
                      keyboardType: TextInputType.number,
                      enabled: metode == 'TUNAI',
                      decoration: InputDecoration(
                        labelText: 'Nominal Uang Diterima',
                        prefixText: 'Rp ',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onChanged: (val) {
                        setDialogState(() {
                          nominalBayar = double.tryParse(val) ?? 0.0;
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    if (metode == 'TUNAI')
                      Wrap(
                        spacing: 6,
                        children: [
                          ActionChip(
                            label: const Text(
                              'Uang Pas',
                              style: TextStyle(fontSize: 11),
                            ),
                            onPressed: () {
                              setDialogState(() {
                                nominalBayar = total;
                                bayarController.text =
                                    total.toInt().toString();
                              });
                            },
                          ),
                          ...[20000, 50000, 100000]
                              .where((n) => n >= total)
                              .map(
                                (nom) => ActionChip(
                                  label: Text(
                                    _currency.format(nom),
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  onPressed: () {
                                    setDialogState(() {
                                      nominalBayar = nom.toDouble();
                                      bayarController.text = nom.toString();
                                    });
                                  },
                                ),
                              ),
                        ],
                      ),
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Uang Kembalian:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          isLunas
                              ? _currency.format(kembali)
                              : 'Kurang ${_currency.format(kembali.abs())}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isLunas ? Colors.green.shade700 : Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    bayarController.dispose();
                    Navigator.pop(ctx);
                  },
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isLunas ? _navy : Colors.grey,
                  ),
                  onPressed: !isLunas
                      ? null
                      : () async {
                          Navigator.pop(ctx);
                          await _eksekusiSimpanTransaksi(
                            nominalBayar,
                            kembali,
                            metode,
                          );
                        },
                  child: const Text(
                    'Selesaikan Transaksi',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Simpan transaksi (ACID) lalu tampilkan struk
  Future<void> _eksekusiSimpanTransaksi(
    double nominalBayar,
    double kembali,
    String metode,
  ) async {
    // Simpan salinan data sebelum keranjang dikosongkan
    final itemsSnapshot = _cart.values.toList();
    final totalItem = _totalItemCart;
    final totalBelanja = _totalBelanjaCart;
    final namaPelanggan =
        _pelangganTerpilih?.namaPelanggan ?? 'Pelanggan Umum';

    try {
      final nomorFaktur = await DatabaseHelper.instance.generateNomorFaktur();
      final waktu = DateTime.now();

      final trx = Transaksi(
        nomorFaktur: nomorFaktur,
        tanggalTransaksi: waktu.toIso8601String(),
        idKaryawan: _activeCashierId,
        idPelanggan: _idPelangganTerpilih,
        totalItem: totalItem,
        totalBelanja: totalBelanja,
        nominalBayar: nominalBayar,
        nominalKembali: kembali,
        metodePembayaran: metode,
      );

      final details = itemsSnapshot.map((item) {
        return DetailTransaksi(
          idTransaksi: 0, // diisi otomatis oleh simpanTransaksi()
          idProduk: item.produk.id!,
          namaProduk: item.produk.nama,
          hargaSatuan: item.produk.hargaJual,
          jumlahQty: item.kuantiti,
          subtotal: item.subtotal,
        );
      }).toList();

      await DatabaseHelper.instance.simpanTransaksi(trx, details);

      if (!mounted) return;
      _tampilkanStruk(
        nomorFaktur: nomorFaktur,
        waktu: waktu,
        namaPelanggan: namaPelanggan,
        items: itemsSnapshot,
        totalBelanja: totalBelanja,
        nominalBayar: nominalBayar,
        kembali: kembali,
        metode: metode,
      );
    } catch (e) {
      if (!mounted) return;
      _tampilkanPesan('Gagal menyimpan transaksi: $e', Colors.red);
      _muatKatalogProduk(); // segarkan stok bila ada perubahan
    }
  }

  // Dialog struk digital
  void _tampilkanStruk({
    required String nomorFaktur,
    required DateTime waktu,
    required String namaPelanggan,
    required List<CartItem> items,
    required double totalBelanja,
    required double nominalBayar,
    required double kembali,
    required String metode,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 28),
            SizedBox(width: 8),
            Text('Transaksi Berhasil!'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'No Faktur: $nomorFaktur',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text('Waktu: ${DateFormat('dd/MM/yyyy HH:mm').format(waktu)}'),
              Text('Kasir: $_activeCashierName'),
              Text('Pelanggan: $namaPelanggan'),
              const Divider(),
              ...items.map(
                (item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '${item.produk.nama} x${item.kuantiti}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      Text(
                        _currency.format(item.subtotal),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total Belanja:'),
                  Text(
                    _currency.format(totalBelanja),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Bayar ($metode):'),
                  Text(_currency.format(nominalBayar)),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Kembalian:'),
                  Text(
                    _currency.format(kembali),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _navy),
            onPressed: () {
              Navigator.pop(ctx);
              _resetCart();
              _muatKatalogProduk(); // segarkan stok katalog
            },
            child: const Text(
              'Selesai & Transaksi Baru',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}