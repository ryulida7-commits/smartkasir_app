// Blueprint / Struktur Data (Model) entitas produk kasir ritel SmartKasir
class Produk {
  // DEKLARASI VARIABEL ATRIBUT MODEL
  final int? id;
  final String kodeProduk;
  final String nama;
  final String kategori;
  final double hargaBeli;
  final double hargaJual;
  final int stok;
  final String gambarUrl;
  final int diskonPersen;

  // Konstruktor konstan dengan parameter wajib (required) dan opsional (default)
  const Produk({
    this.id,
    required this.kodeProduk,
    required this.nama,
    required this.kategori,
    required this.hargaBeli,
    required this.hargaJual,
    required this.stok,
    required this.gambarUrl,
    this.diskonPersen = 0,
  });

  // --- METODE SERIALISASI (DART OBJECT -> SQLITE ROW MAP) ---
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'kode_produk': kodeProduk,
      'nama_produk': nama,
      'kategori': kategori,
      'harga_beli': hargaBeli,
      'harga_jual': hargaJual,
      'stok': stok,
      'gambar_path': gambarUrl,
      'diskon_persen': diskonPersen,
      'created_at': DateTime.now().toIso8601String(),
    };
  }

  // --- METODE DESERIALISASI (SQLITE ROW MAP -> DART OBJECT) ---
  factory Produk.fromMap(Map<String, dynamic> map) {
    return Produk(
      id: map['id'] as int?,
      kodeProduk: map['kode_produk'] as String,
      nama: map['nama_produk'] as String,
      kategori: map['kategori'] as String,
      hargaBeli: (map['harga_beli'] as num).toDouble(),
      hargaJual: (map['harga_jual'] as num).toDouble(),
      stok: map['stok'] as int,
      gambarUrl: map['gambar_path'] as String? ?? '',
      diskonPersen: map['diskon_persen'] as int? ?? 0,
    );
  }
}

// --- DATA SEEDING AWAL PRODUK BAWAAN SMARTKASIR ---
final List<Produk> produkAwalSQLite = [
  const Produk(
    kodeProduk: 'PRD-001',
    nama: 'Kopi Susu Gula Aren 250ml',
    kategori: 'Minuman',
    hargaBeli: 10000,
    hargaJual: 18000,
    stok: 24,
    gambarUrl: 'https://images.unsplash.com/photo-1541167760496-1628856ab772?w=500',
  ),
  const Produk(
    kodeProduk: 'PRD-002',
    nama: 'Roti Bakar Cokelat Keju',
    kategori: 'Makanan',
    hargaBeli: 8000,
    hargaJual: 15000,
    stok: 5,
    gambarUrl: 'https://rri-portal-app-assets.obs.ap-southeast-4.myhuaweicloud.com/upload/berita/image/semarang/thumbs/full_1773710414185680_cfe941a070_berita_semarang.webp',
  ),
  const Produk(
    kodeProduk: 'PRD-003',
    nama: 'Matcha Latte Ice',
    kategori: 'Minuman',
    hargaBeli: 12000,
    hargaJual: 22000,
    stok: 0,
    gambarUrl: 'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcR_LOD2CDPglovld6WwHjNUY_ZExnYKL9AsbPUfIMXttr5jz_I1Ep9MzUjb&s=10',
  ),
  const Produk(
    kodeProduk: 'PRD-004',
    nama: 'Nasi Goreng Banjar Spesial',
    kategori: 'Makanan',
    hargaBeli: 15000,
    hargaJual: 25000,
    stok: 12,
    gambarUrl: 'https://cdn.yummy.co.id/content-images/images/20210909/UavJxpYpcGZJOEXhAkrPTCkmlp9TNwyZ-31363331313838373339d41d8cd98f00b204e9800998ecf8427e.jpg?x-oss-process=image/resize,w_600,h_600,m_fill,image/format,webp',
    diskonPersen: 10,
  ),
  const Produk(
    kodeProduk: 'PRD-005',
    nama: 'Keripik Singkong Pedas Manis',
    kategori: 'Snack',
    hargaBeli: 6000,
    hargaJual: 12000,
    stok: 30,
    gambarUrl: 'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcQKW337-cudURJZC9eMdZFE4YvOelRouW42JydBErTwlgp1RgeTdmArf5U&s=10',
  ),
  const Produk(
    kodeProduk: 'PRD-006',
    nama: 'Pisang Goreng Pasir Crispy',
    kategori: 'Snack',
    hargaBeli: 7000,
    hargaJual: 14000,
    stok: 8,
    gambarUrl: 'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcTZJ6WXXgJI1kYE8WUdZO19bCNvltYBZP-263-G0psW0LcpVykdm06Cgbnn&s=10',
  ),
];