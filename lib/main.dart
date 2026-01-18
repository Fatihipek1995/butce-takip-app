import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:convert'; // <-- JSON hatasını bu çözer
import 'package:shared_preferences/shared_preferences.dart'; // <-- SharedPreferences hatasını bu çözer

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // 1. Veritabanını Başlat (Burası eksikti)
  await Hive.initFlutter();
  await Hive.openBox('transactions'); 
  
  // 2. Tarih Formatını Başlat (Kırmızı hatayı çözen kısım)
  await initializeDateFormatting('tr_TR', null);

  runApp(const FinansApp());
}

class FinansApp extends StatelessWidget {
  const FinansApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kişisel Finans',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.teal,
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.teal,
          brightness: Brightness.light,
        ),
        cardTheme: CardThemeData(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      home: const AnaSayfa(),
    );
  }
}

class AnaSayfa extends StatefulWidget {
  const AnaSayfa({super.key});

  @override
  State<AnaSayfa> createState() => _AnaSayfaState();
}

class _AnaSayfaState extends State<AnaSayfa> {
  List<Islem> islemler = [];
  bool _yukleniyor = true;
  
  // Gelir Kategorileri
  final List<Map<String, dynamic>> gelirKategorileri = [
    {'isim': 'Maaş', 'ikon': Icons.attach_money, 'tip': 'gelir'},
    {'isim': 'Ek İş', 'ikon': Icons.work, 'tip': 'gelir'},
    {'isim': 'Yatırım', 'ikon': Icons.trending_up, 'tip': 'gelir'},
    {'isim': 'Hediye', 'ikon': Icons.card_giftcard, 'tip': 'gelir'},
    {'isim': 'Kira Geliri', 'ikon': Icons.home, 'tip': 'gelir'},
    {'isim': 'Diğer', 'ikon': Icons.add_circle, 'tip': 'gelir'},
  ];

  // Gider Kategorileri
  final List<Map<String, dynamic>> giderKategorileri = [
    {'isim': 'Gıda', 'ikon': Icons.restaurant, 'tip': 'gider'},
    {'isim': 'Ulaşım', 'ikon': Icons.directions_bus, 'tip': 'gider'},
    {'isim': 'Market', 'ikon': Icons.shopping_cart, 'tip': 'gider'},
    {'isim': 'Fatura', 'ikon': Icons.receipt, 'tip': 'gider'},
    {'isim': 'Sağlık', 'ikon': Icons.local_hospital, 'tip': 'gider'},
    {'isim': 'Eğlence', 'ikon': Icons.movie, 'tip': 'gider'},
    {'isim': 'Eğitim', 'ikon': Icons.school, 'tip': 'gider'},
    {'isim': 'Giyim', 'ikon': Icons.checkroom, 'tip': 'gider'},
    {'isim': 'Spor', 'ikon': Icons.sports_soccer, 'tip': 'gider'},
    {'isim': 'Seyahat', 'ikon': Icons.flight, 'tip': 'gider'},
    {'isim': 'Kira', 'ikon': Icons.home, 'tip': 'gider'},
    {'isim': 'Diğer', 'ikon': Icons.category, 'tip': 'gider'},
  ];

  // Tüm kategoriler (geriye uyumluluk için)
  List<Map<String, dynamic>> get kategoriler => [
        ...gelirKategorileri,
        ...giderKategorileri,
      ];

  double getToplamGelir() {
    return islemler
        .where((i) => i.tip == 'gelir')
        .fold(0.0, (sum, i) => sum + i.tutar);
  }

  double getToplamGider() {
    return islemler
        .where((i) => i.tip == 'gider')
        .fold(0.0, (sum, i) => sum + i.tutar);
  }

  double getBakiye() {
    return getToplamGelir() - getToplamGider();
  }

  double getAylikToplamGelir() {
    final now = DateTime.now();
    return islemler
        .where((i) =>
            i.tip == 'gelir' &&
            i.tarih.year == now.year &&
            i.tarih.month == now.month)
        .fold(0.0, (sum, i) => sum + i.tutar);
  }

  double getAylikToplamGider() {
    final now = DateTime.now();
    return islemler
        .where((i) =>
            i.tip == 'gider' &&
            i.tarih.year == now.year &&
            i.tarih.month == now.month)
        .fold(0.0, (sum, i) => sum + i.tutar);
  }

  Widget _buildAylikOzeti(String baslik, double tutar, Color renk) {
    return Column(
      children: [
        Text(
          baslik,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '₺${tutar.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: renk,
          ),
        ),
      ],
    );
  }


  // İşlemleri tarihe göre grupla
  Map<DateTime, List<Islem>> _gruplanmisIslemler() {
    final Map<DateTime, List<Islem>> groupedData = {};
    final siraliIslemler = List<Islem>.from(islemler)
      ..sort((a, b) => b.tarih.compareTo(a.tarih)); // Yeniye göre sırala

    for (var islem in siraliIslemler) {
      final dateKey = DateTime(islem.tarih.year, islem.tarih.month, islem.tarih.day);
      groupedData.putIfAbsent(dateKey, () => []).add(islem);
    }
    return groupedData;
  }

  // Tarih Başlığı (Header) için formatlama
  String _formatGunBasligi(DateTime tarih) {
    final today = DateTime.now();
    final yesterday = DateTime.now().subtract(const Duration(days: 1));

    if (tarih.year == today.year &&
        tarih.month == today.month &&
        tarih.day == today.day) {
      return 'Bugün';
    } else if (tarih.year == yesterday.year &&
               tarih.month == yesterday.month &&
               tarih.day == yesterday.day) {
      return 'Dün';
    } else {
      return DateFormat('d MMM', 'tr_TR').format(tarih); // Örn: 16 Oca
    }
  }

  Widget _buildGroupedIslemListesi() {
    if (islemler.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              size: 80,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'Henüz işlem yok',
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'İşlem eklemek için + butonuna tıklayın',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      );
    }

    final groupedIslemler = _gruplanmisIslemler();
    final tarihSiraliAnahtarlar = groupedIslemler.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: tarihSiraliAnahtarlar.length,
      itemBuilder: (context, index) {
        final tarih = tarihSiraliAnahtarlar[index];
        final gununIslemleri = groupedIslemler[tarih]!;

        // Günün toplam gelir/giderini hesapla
        double gunlukToplamGelir = gununIslemleri
            .where((i) => i.tip == 'gelir')
            .fold(0.0, (sum, i) => sum + i.tutar);
        double gunlukToplamGider = gununIslemleri
            .where((i) => i.tip == 'gider')
            .fold(0.0, (sum, i) => sum + i.tutar);
        
        final gunlukToplamBakiye = gunlukToplamGelir - gunlukToplamGider;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Gün Başlığı (Header)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatGunBasligi(tarih),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[800],
                    ),
                  ),
                  Text(
                    '₺${gunlukToplamBakiye.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: gunlukToplamBakiye >= 0 ? Colors.green[700] : Colors.red[700],
                    ),
                  ),
                ],
              ),
            ),
            // İşlemler
            ...gununIslemleri.map((islem) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Dismissible(
                  key: ValueKey(islem.tarih.millisecondsSinceEpoch.toString() + islem.tutar.toString()),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: BoxDecoration(
                      color: Colors.red[600],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  confirmDismiss: (direction) async {
                    return await showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('İşlemi Sil'),
                        content: const Text('Bu işlemi silmek istediğinizden emin misiniz?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('İptal'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context, true),
                            style: TextButton.styleFrom(foregroundColor: Colors.red),
                            child: const Text('Sil'),
                          ),
                        ],
                      ),
                    );
                  },
                  onDismissed: (direction) {
                    final originalIndex = islemler.indexOf(islem);
                    setState(() {
                      islemler.removeAt(originalIndex);
                    });
                    _verileriKaydet();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('İşlem silindi'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  child: Card(
                    margin: EdgeInsets.zero,
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      onLongPress: () {
                        final originalIndex = islemler.indexOf(islem);
                        _islemDuzenleDialog(context, originalIndex);
                      },
                      leading: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: (islem.tip == 'gelir' ? Colors.green[100] : Colors.red[100]),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          islem.iconData,
                          color: (islem.tip == 'gelir' ? Colors.green[700] : Colors.red[700]),
                          size: 24,
                        ),
                      ),
                      title: Text(
                        islem.kategori,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      subtitle: Text(
                        islem.aciklama != null && islem.aciklama!.isNotEmpty ? islem.aciklama! : 'Açıklama yok',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey[600],
                        ),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${islem.tip == 'gelir' ? '+' : '-'}₺${islem.tutar.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: (islem.tip == 'gelir' ? Colors.green[700] : Colors.red[700]),
                            ),
                          ),
                          Text(
                            DateFormat('HH:mm').format(islem.tarih),
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey[500],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  // Veri yükleme
  Future<void> _verileriYukle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final veriString = prefs.getString('islemler');
      
      if (veriString != null && veriString.isNotEmpty) {
        final List<dynamic> decodedList = json.decode(veriString);
        setState(() {
          islemler = decodedList
              .map((item) => Islem.fromJson(item as Map<String, dynamic>))
              .toList();
        });
      }
    } catch (e) {
      // Hata durumunda boş liste ile devam et
      debugPrint('Veri yükleme hatası: $e');
    } finally {
      setState(() {
        _yukleniyor = false;
      });
    }
  }

  // Veri kaydetme
  Future<void> _verileriKaydet() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<Map<String, dynamic>> jsonList = 
          islemler.map((islem) => islem.toJson()).toList();
      final veriString = json.encode(jsonList);
      await prefs.setString('islemler', veriString);
    } catch (e) {
      debugPrint('Veri kaydetme hatası: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Veri kaydedilirken bir hata oluştu'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _verileriYukle();
  }

  @override
  Widget build(BuildContext context) {
    // Yükleniyor durumunu kontrol et
    if (_yukleniyor) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final toplamGelir = getToplamGelir();
    final toplamGider = getToplamGider();
    final bakiye = getBakiye();

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text(
          'Kişisel Finans',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        elevation: 0,
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.teal[400]!, Colors.teal[600]!],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      drawer: _buildDrawer(context),
      body: Column(
        children: [
          // Özet Kartları
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.teal[400]!, Colors.teal[600]!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              children: [
                // Bakiye Kartı
                Card(
                  color: Colors.white,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        const Text(
                          'Toplam Bakiye',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '₺${bakiye.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: bakiye >= 0 ? Colors.green[700] : Colors.red[700],
                          ),
                        ),
                        const Divider(height: 24, thickness: 1),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildAylikOzeti(
                                'Aylık Gelir', getAylikToplamGelir(), Colors.green[700]!),
                            _buildAylikOzeti(
                                'Aylık Gider', getAylikToplamGider(), Colors.red[700]!),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Gelir ve Gider Kartları
                Row(
                  children: [
                    Expanded(
                      child: Card(
                        color: Colors.green[50],
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.trending_up, color: Colors.green[700], size: 20),
                                  const SizedBox(width: 4),
                                  const Text(
                                    'Gelir',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '₺${toplamGelir.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green[700],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Card(
                        color: Colors.red[50],
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.trending_down, color: Colors.red[700], size: 20),
                                  const SizedBox(width: 4),
                                  const Text(
                                    'Gider',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '₺${toplamGider.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red[700],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // İşlem Listesi
          Expanded(
            child: _buildGroupedIslemListesi(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _islemEkleDialog(context),
        backgroundColor: Colors.teal[600],
        icon: const Icon(Icons.add),
        label: const Text('İşlem Ekle'),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      child: Column(
        children: [
          // Drawer Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 50, bottom: 20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.teal[400]!, Colors.teal[600]!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.account_balance_wallet,
                    size: 48,
                    color: Colors.teal[700],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Kişisel Finans',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Bütçe Takip Uygulaması',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withOpacity(0.9),
                  ),
                ),
              ],
            ),
          ),
          // Menü Öğeleri
          ListTile(
            leading: Icon(Icons.home, color: Colors.teal[700]),
            title: const Text(
              'Ana Sayfa',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            onTap: () {
              Navigator.pop(context); // Drawer'ı kapat
            },
          ),
          ListTile(
            leading: Icon(Icons.pie_chart, color: Colors.teal[700]),
            title: const Text(
              'İstatistikler',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            onTap: () {
              Navigator.pop(context); // Drawer'ı kapat
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => IstatistiklerSayfasi(islemler: islemler, kategoriler: kategoriler),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _islemEkleDialog(BuildContext context) {
    String? secilenKategori;
    int? secilenIconCode;
    int secilenTipIndex = 1; // 0: Gelir, 1: Gider
    final tutarController = TextEditingController();
    final aciklamaController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => DefaultTabController(
          initialIndex: secilenTipIndex,
          length: 2,
          child: Container(
            height: MediaQuery.of(context).size.height * 0.85,
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
              left: 16,
              right: 16,
              top: 16,
            ),
            child: Column(
              children: [
                // Başlık ve Kapat Butonu
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Yeni İşlem',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Tab Bar - Gelir/Gider
                Container(
                  decoration: BoxDecoration(
                    color: Colors.grey[200],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TabBar(
                    onTap: (index) {
                      setModalState(() {
                        secilenTipIndex = index;
                        secilenKategori = null;
                        secilenIconCode = null;
                      });
                    },
                    indicator: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: secilenTipIndex == 0 ? Colors.green[400] : Colors.red[400],
                    ),
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.grey[700],
                    tabs: const [
                      Tab(
                        icon: Icon(Icons.trending_up),
                        text: 'Gelir',
                      ),
                      Tab(
                        icon: Icon(Icons.trending_down),
                        text: 'Gider',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Kategori Grid - İkon Seçimi
                Expanded(
                  child: TabBarView(
                    children: [
                      // Gelir Kategorileri
                      _buildKategoriGrid(
                        gelirKategorileri,
                        secilenKategori,
                        secilenIconCode,
                        (kategori, iconCode) {
                          setModalState(() {
                            secilenKategori = kategori;
                            secilenIconCode = iconCode;
                          });
                        },
                        Colors.green,
                      ),
                      // Gider Kategorileri
                      _buildKategoriGrid(
                        giderKategorileri,
                        secilenKategori,
                        secilenIconCode,
                        (kategori, iconCode) {
                          setModalState(() {
                            secilenKategori = kategori;
                            secilenIconCode = iconCode;
                          });
                        },
                        Colors.red,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Tutar Input
                TextField(
                  controller: tutarController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Tutar (₺)',
                    prefixIcon: const Icon(Icons.currency_lira),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
                const SizedBox(height: 16),

                // Açıklama Input (opsiyonel)
                TextField(
                  controller: aciklamaController,
                  decoration: InputDecoration(
                    labelText: 'Açıklama (opsiyonel)',
                    prefixIcon: const Icon(Icons.description),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
                const SizedBox(height: 24),

                // Kaydet Butonu
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      if (secilenKategori != null && secilenIconCode != null && tutarController.text.isNotEmpty) {
                        final tutar = double.tryParse(tutarController.text.replaceAll(',', '.'));
                        if (tutar != null && tutar > 0) {
                          final tip = secilenTipIndex == 0 ? 'gelir' : 'gider';
                          setState(() {
                            islemler.insert(
                              0,
                              Islem(
                                kategori: secilenKategori!,
                                tutar: tutar,
                                tip: tip,
                                tarih: DateTime.now(),
                                aciklama: aciklamaController.text.isEmpty 
                                    ? null 
                                    : aciklamaController.text,
                                iconCode: secilenIconCode,
                              ),
                            );
                          });
                          _verileriKaydet();
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${tip == 'gelir' ? 'Gelir' : 'Gider'} eklendi'),
                              backgroundColor: tip == 'gelir' 
                                  ? Colors.green 
                                  : Colors.red,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Lütfen kategori seçin ve tutar girin'),
                            backgroundColor: Colors.orange,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: secilenTipIndex == 0 
                          ? Colors.green[600] 
                          : Colors.red[600],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Kaydet',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Kategori Grid Widget'ı
  Widget _buildKategoriGrid(
    List<Map<String, dynamic>> kategoriler,
    String? secilenKategori,
    int? secilenIconCode,
    Function(String, int) onKategoriSecildi,
    MaterialColor tipRengi,
  ) {
    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.85,
      ),
      itemCount: kategoriler.length,
      itemBuilder: (context, index) {
        final kategori = kategoriler[index];
        final kategoriAdi = kategori['isim'] as String;
        final icon = kategori['ikon'] as IconData;
        final iconCode = icon.codePoint;
        final secili = secilenKategori == kategoriAdi && secilenIconCode == iconCode;

        return GestureDetector(
          onTap: () => onKategoriSecildi(kategoriAdi, iconCode),
          child: Container(
            decoration: BoxDecoration(
              color: secili ? tipRengi[100] : Colors.grey[50],
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: secili ? tipRengi[600]! : Colors.grey[300]!,
                width: secili ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: secili ? tipRengi[400] : Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    color: secili ? Colors.white : Colors.grey[700],
                    size: 28,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  kategoriAdi,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: secili ? FontWeight.bold : FontWeight.normal,
                    color: secili ? tipRengi[700] : Colors.grey[700],
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _islemDuzenleDialog(BuildContext context, int index) {
    final mevcutIslem = islemler[index];
    String? secilenKategori = mevcutIslem.kategori;
    int? secilenIconCode = mevcutIslem.iconCode;
    int secilenTipIndex = mevcutIslem.tip == 'gelir' ? 0 : 1;
    final tutarController = TextEditingController(text: mevcutIslem.tutar.toString());
    final aciklamaController = TextEditingController(text: mevcutIslem.aciklama ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => DefaultTabController(
          initialIndex: secilenTipIndex,
          length: 2,
          child: Container(
            height: MediaQuery.of(context).size.height * 0.85,
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
              left: 16,
              right: 16,
              top: 16,
            ),
            child: Column(
              children: [
                // Başlık ve Kapat Butonu
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'İşlemi Düzenle',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Tab Bar - Gelir/Gider
                Container(
                  decoration: BoxDecoration(
                    color: Colors.grey[200],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TabBar(
                    onTap: (index) {
                      setModalState(() {
                        secilenTipIndex = index;
                        // Eğer mevcut kategori farklı tipte kategorilerdeyse, sıfırla
                        final mevcutKategoriler = index == 0 ? gelirKategorileri : giderKategorileri;
                        if (!mevcutKategoriler.any((k) => k['isim'] == secilenKategori)) {
                          secilenKategori = null;
                          secilenIconCode = null;
                        }
                      });
                    },
                    indicator: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: secilenTipIndex == 0 ? Colors.green[400] : Colors.red[400],
                    ),
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.grey[700],
                    tabs: const [
                      Tab(
                        icon: Icon(Icons.trending_up),
                        text: 'Gelir',
                      ),
                      Tab(
                        icon: Icon(Icons.trending_down),
                        text: 'Gider',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Kategori Grid - İkon Seçimi
                Expanded(
                  child: TabBarView(
                    children: [
                      // Gelir Kategorileri
                      _buildKategoriGrid(
                        gelirKategorileri,
                        secilenKategori,
                        secilenIconCode,
                        (kategori, iconCode) {
                          setModalState(() {
                            secilenKategori = kategori;
                            secilenIconCode = iconCode;
                          });
                        },
                        Colors.green,
                      ),
                      // Gider Kategorileri
                      _buildKategoriGrid(
                        giderKategorileri,
                        secilenKategori,
                        secilenIconCode,
                        (kategori, iconCode) {
                          setModalState(() {
                            secilenKategori = kategori;
                            secilenIconCode = iconCode;
                          });
                        },
                        Colors.red,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Tutar Input
                TextField(
                  controller: tutarController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Tutar (₺)',
                    prefixIcon: const Icon(Icons.currency_lira),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
                const SizedBox(height: 16),

                // Açıklama Input (opsiyonel)
                TextField(
                  controller: aciklamaController,
                  decoration: InputDecoration(
                    labelText: 'Açıklama (opsiyonel)',
                    prefixIcon: const Icon(Icons.description),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
                const SizedBox(height: 24),

                // Güncelle Butonu
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      if (secilenKategori != null && secilenIconCode != null && tutarController.text.isNotEmpty) {
                        final tutar = double.tryParse(tutarController.text.replaceAll(',', '.'));
                        if (tutar != null && tutar > 0) {
                          final tip = secilenTipIndex == 0 ? 'gelir' : 'gider';
                          setState(() {
                            islemler[index] = Islem(
                              kategori: secilenKategori!,
                              tutar: tutar,
                              tip: tip,
                              tarih: mevcutIslem.tarih, // Tarih değişmesin
                              aciklama: aciklamaController.text.isEmpty 
                                  ? null 
                                  : aciklamaController.text,
                              iconCode: secilenIconCode,
                            );
                          });
                          _verileriKaydet();
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${tip == 'gelir' ? 'Gelir' : 'Gider'} güncellendi'),
                              backgroundColor: tip == 'gelir' 
                                  ? Colors.green 
                                  : Colors.red,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Lütfen kategori seçin ve tutar girin'),
                            backgroundColor: Colors.orange,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue[600],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Güncelle',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _silOnayiGoster(BuildContext context, int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('İşlemi Sil'),
        content: const Text('Bu işlemi silmek istediğinizden emin misiniz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                islemler.removeAt(index);
              });
              _verileriKaydet(); // Veriyi kaydet
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('İşlem silindi'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
  }
}

// İstatistikler Sayfası
class IstatistiklerSayfasi extends StatelessWidget {
  final List<Islem> islemler;
  final List<Map<String, dynamic>> kategoriler;

  IstatistiklerSayfasi({
    super.key,
    required this.islemler,
    required this.kategoriler,
  });

  // Kategori bazında gider dağılımını hesapla
  Map<String, double> _kategoriGiderleri() {
    final Map<String, double> kategoriGiderleri = {};
    for (var islem in islemler) {
      if (islem.tip == 'gider') {
        kategoriGiderleri[islem.kategori] = 
            (kategoriGiderleri[islem.kategori] ?? 0) + islem.tutar;
      }
    }
    return kategoriGiderleri;
  }

  double _getToplamGider() {
    return islemler
        .where((i) => i.tip == 'gider')
        .fold(0.0, (sum, i) => sum + i.tutar);
  }

  // Pasta grafiği renkleri
  final List<Color> _grafikRenkleri = [
    Colors.red[400]!,
    Colors.orange[400]!,
    Colors.amber[400]!,
    Colors.yellow[400]!,
    Colors.lime[400]!,
    Colors.green[400]!,
    Colors.teal[400]!,
    Colors.cyan[400]!,
    Colors.blue[400]!,
    Colors.indigo[400]!,
    Colors.purple[400]!,
    Colors.pink[400]!,
  ];

  @override
  Widget build(BuildContext context) {
    final kategoriGiderleri = _kategoriGiderleri();
    final toplamGider = _getToplamGider();

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text(
          'İstatistikler',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        elevation: 0,
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.teal[400]!, Colors.teal[600]!],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      body: kategoriGiderleri.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.pie_chart_outline,
                    size: 100,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Henüz gider bilgisi yok',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Gider ekleyerek istatistikleri görebilirsiniz',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  // Başlık
                  Text(
                    'Gider Dağılımı',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[800],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Toplam Gider: ₺${toplamGider.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 40),

                  // Pasta Grafiği - Büyük ve Ortalanmış
                  Center(
                    child: SizedBox(
                      height: 300,
                      width: 300,
                      child: PieChart(
                        PieChartData(
                          sections: _buildPieChartSections(kategoriGiderleri, toplamGider),
                          centerSpaceRadius: 80,
                          sectionsSpace: 3,
                          startDegreeOffset: -90,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 48),

                  // Detaylı Lejand
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.legend_toggle, color: Colors.teal[700], size: 24),
                            const SizedBox(width: 8),
                            Text(
                              'Kategori Detayları',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey[800],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        ..._buildLegendItems(kategoriGiderleri, toplamGider),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  List<PieChartSectionData> _buildPieChartSections(
      Map<String, double> kategoriGiderleri, double toplamGider) {
    final List<PieChartSectionData> sections = [];
    final sortedEntries = kategoriGiderleri.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    for (int i = 0; i < sortedEntries.length; i++) {
      final entry = sortedEntries[i];
      final yuzde = (entry.value / toplamGider * 100);
      final color = _grafikRenkleri[i % _grafikRenkleri.length];

      sections.add(
        PieChartSectionData(
          value: entry.value,
          title: yuzde > 5 ? '${yuzde.toStringAsFixed(1)}%' : '',
          color: color,
          radius: 100,
          titleStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      );
    }

    return sections;
  }

  List<Widget> _buildLegendItems(
      Map<String, double> kategoriGiderleri, double toplamGider) {
    final sortedEntries = kategoriGiderleri.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return sortedEntries.map((entry) {
      final index = sortedEntries.indexOf(entry);
      final color = _grafikRenkleri[index % _grafikRenkleri.length];
      final yuzde = (entry.value / toplamGider * 100);

      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          children: [
            // Renk Göstergesi
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: color.withOpacity(0.3),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            // Kategori Adı
            Expanded(
              child: Text(
                entry.key,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 16),
            // Tutar
            Text(
              '₺${entry.value.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.grey[800],
              ),
            ),
            const SizedBox(width: 12),
            // Yüzde
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.teal[50],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${yuzde.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.teal[700],
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }
}

class Islem {
  final String kategori;
  final double tutar;
  final String tip; // 'gelir' veya 'gider'
  final DateTime tarih;
  final String? aciklama;
  final int iconCode; // IconData'nın codePoint değeri

  Islem({
    required this.kategori,
    required this.tutar,
    required this.tip,
    required this.tarih,
    this.aciklama,
    int? iconCode,
  }) : iconCode = iconCode ?? Icons.category.codePoint; // Varsayılan ikon

  // JSON'a dönüştürme
  Map<String, dynamic> toJson() {
    return {
      'kategori': kategori,
      'tutar': tutar,
      'tip': tip,
      'tarih': tarih.toIso8601String(),
      'aciklama': aciklama,
      'iconCode': iconCode,
    };
  }

  // JSON'dan oluşturma
  factory Islem.fromJson(Map<String, dynamic> json) {
    return Islem(
      kategori: json['kategori'] as String,
      tutar: (json['tutar'] as num).toDouble(),
      tip: json['tip'] as String,
      tarih: DateTime.parse(json['tarih'] as String),
      aciklama: json['aciklama'] as String?,
      iconCode: json['iconCode'] as int? ?? Icons.category.codePoint,
    );
  }

  // IconData'yı codePoint'ten oluştur
  IconData get iconData => IconData(iconCode, fontFamily: 'MaterialIcons');
}