import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:convert'; // <-- JSON hatasını bu çözer
import 'package:shared_preferences/shared_preferences.dart'; // <-- SharedPreferences hatasını bu çözer
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'statistics_page.dart';
import 'services/export_service.dart';
import 'services/currency_service.dart';
import 'services/exchange_rate_service.dart';
import 'services/tcmb_service.dart';
import 'debt_page.dart';
import 'pages/settings_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // 1. Veritabanını Başlat (Burası eksikti)
  await Hive.initFlutter();
  await Hive.openBox('transactions');
  await Hive.openBox('budgets'); // Bütçe limitleri için
  await Hive.openBox('debts'); // Borç ve alacaklar için
  await Hive.openBox('settings'); // Ayarlar için
  await Hive.openBox('accounts'); // Hesaplar için
  await Hive.openBox('categories'); // Kategoriler için 
  
  // 2. Tarih Formatını Başlat (Kırmızı hatayı çözen kısım)
  await initializeDateFormatting('tr_TR', null);

  runApp(const FinansApp());
}

// Minimalist & Flat palette – açık mavi tema
class FinansAppColors {
  static const Color primary = Color(0xFF64B5F6); // Açık mavi (Blue 300)
  static const Color primaryIndigo = Color(0xFF64B5F6); // Alias for compatibility
  static const Color primaryIndigoLight = Color(0xFF90CAF9); // Daha açık mavi (Blue 200)
  static const Color secondary = Color(0xFF424242); // Black87
  static const Color background = Colors.white;
  static const Color backgroundGray = Color(0xFFFAFAFA);
  static const Color textDark = Color(0xFF212121);
  static const Color textGray = Color(0xFF757575);
  static const Color expenseRed = Color(0xFFE57373); // Soft red
  static const Color incomeGreen = Color(0xFF81C784); // Soft green

  /// Pastel colors for transaction category icons (flat list style)
  static const List<Color> pastelColors = [
    Color(0xFFB3E5FC), Color(0xFFF8BBD9), Color(0xFFD1C4E9),
    Color(0xFFC8E6C9), Color(0xFFFFE0B2), Color(0xFFB2DFDB),
    Color(0xFFF5C6EC), Color(0xFFBBDEFB), Color(0xFFDCEDC8),
    Color(0xFFCFD8DC), Color(0xFFFFCCBC), Color(0xFFD7CCC8),
  ];
  static Color pastelForCategory(String category) {
    final i = category.hashCode.abs() % pastelColors.length;
    return pastelColors[i];
  }
}

// Theme Manager
class ThemeManager extends ChangeNotifier {
  static final ThemeManager _instance = ThemeManager._internal();
  factory ThemeManager() => _instance;
  ThemeManager._internal();

  bool _isDarkMode = false;
  late Box _settingsBox;

  bool get isDarkMode => _isDarkMode;

  Future<void> init() async {
    _settingsBox = Hive.box('settings');
    _isDarkMode = _settingsBox.get('isDarkMode', defaultValue: false) as bool;
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    _isDarkMode = !_isDarkMode;
    await _settingsBox.put('isDarkMode', _isDarkMode);
    notifyListeners();
  }

  void setTheme(bool isDark) {
    _isDarkMode = isDark;
    _settingsBox.put('isDarkMode', _isDarkMode);
    notifyListeners();
  }
}

class FinansApp extends StatefulWidget {
  const FinansApp({super.key});

  @override
  State<FinansApp> createState() => _FinansAppState();
}

class _FinansAppState extends State<FinansApp> {
  final _themeManager = ThemeManager();
  final _currencyManager = CurrencyManager();
  final _exchangeRateService = ExchangeRateService();

  @override
  void initState() {
    super.initState();
    _themeManager.init();
    _currencyManager.init();
    // Kur dönüşümü için TCMB kurlarını arka planda yükle
    fetchTCMBRates().then((result) {
      if (result.isSuccess) {
        ExchangeRateService().updateRates(
          usdForexSelling: result.usdForexSelling,
          eurForexSelling: result.eurForexSelling,
        );
      }
    });
  }

  // Dark Theme Colors (amber accent on dark)
  static const Color darkBackground = Color(0xFF121212);
  static const Color darkSurface = Color(0xFF1E1E1E);
  static const Color darkPrimaryIndigo = Color(0xFF64B5F6); // Açık mavi for dark mode
  static const Color darkTextLight = Color(0xFFE0E0E0);
  static const Color darkTextGray = Color(0xFFB0B0B0);

  ThemeData get lightTheme => ThemeData(
    primaryColor: FinansAppColors.primary,
    scaffoldBackgroundColor: FinansAppColors.background,
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: ColorScheme.light(
      primary: FinansAppColors.primary,
      secondary: FinansAppColors.secondary,
      surface: Colors.white,
      background: FinansAppColors.background,
      onPrimary: FinansAppColors.textDark,
      onSecondary: Colors.white,
      onSurface: FinansAppColors.textDark,
      onBackground: FinansAppColors.textDark,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shadowColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    ),
    textTheme: const TextTheme(
      displayLarge: TextStyle(
        fontSize: 34,
        fontWeight: FontWeight.bold,
        color: FinansAppColors.textDark,
        letterSpacing: -0.5,
      ),
      displayMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.bold,
        color: FinansAppColors.textDark,
        letterSpacing: -0.5,
      ),
      displaySmall: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.bold,
        color: FinansAppColors.textDark,
        letterSpacing: -0.3,
      ),
      headlineMedium: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: FinansAppColors.textDark,
        letterSpacing: -0.3,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: FinansAppColors.textDark,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.normal,
        color: FinansAppColors.textDark,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.normal,
        color: FinansAppColors.textGray,
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: FinansAppColors.primary,
      elevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: FinansAppColors.textDark),
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: FinansAppColors.textDark,
        letterSpacing: -0.3,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: FinansAppColors.primary,
      foregroundColor: FinansAppColors.textDark,
      elevation: 0,
    ),
  );

  ThemeData get darkTheme => ThemeData(
    primaryColor: darkPrimaryIndigo,
    scaffoldBackgroundColor: darkBackground,
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.dark(
      primary: darkPrimaryIndigo,
      secondary: const Color(0xFF7986CB),
      surface: darkSurface,
      background: darkBackground,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: darkTextLight,
      onBackground: darkTextLight,
    ),
    cardTheme: CardThemeData(
      color: darkSurface,
      elevation: 0,
      shadowColor: Colors.black.withOpacity(0.3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
    ),
    textTheme: TextTheme(
      displayLarge: TextStyle(
        fontSize: 34,
        fontWeight: FontWeight.bold,
        color: darkTextLight,
        letterSpacing: -0.5,
      ),
      displayMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.bold,
        color: darkTextLight,
        letterSpacing: -0.5,
      ),
      displaySmall: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.bold,
        color: darkTextLight,
        letterSpacing: -0.3,
      ),
      headlineMedium: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: darkTextLight,
        letterSpacing: -0.3,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: darkTextLight,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.normal,
        color: darkTextLight,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.normal,
        color: darkTextGray,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: darkSurface,
      elevation: 0,
      centerTitle: true,
      iconTheme: const IconThemeData(color: darkTextLight),
      titleTextStyle: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: darkTextLight,
        letterSpacing: -0.3,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: FinansAppColors.primary,
      foregroundColor: FinansAppColors.textDark,
      elevation: 0,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_themeManager, _currencyManager, _exchangeRateService]),
      builder: (context, child) {
        return MaterialApp(
          title: 'Cüzdan',
          debugShowCheckedModeBanner: false,
          theme: lightTheme,
          darkTheme: darkTheme,
          themeMode: _themeManager.isDarkMode ? ThemeMode.dark : ThemeMode.light,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('tr', 'TR'),
            Locale('en', 'US'),
          ],
          locale: const Locale('tr', 'TR'),
          home: const AnaSayfa(),
        );
      },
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
  List<Account> accounts = [];
  List<CategoryItem> categories = []; // Dynamic categories from Hive
  bool _yukleniyor = true;
  int _selectedIndex = 0; // BottomNavigationBar için
  bool _exporting = false; // Export işlemi için loading durumu
  late Box _accountsBox;
  late Box _categoriesBox;
  
  // Hardcoded default categories (for migration only)
  final List<Map<String, dynamic>> _defaultGelirKategorileri = [
    {'isim': 'Maaş', 'ikon': Icons.attach_money, 'tip': 'gelir'},
    {'isim': 'Ek İş', 'ikon': Icons.work, 'tip': 'gelir'},
    {'isim': 'Yatırım', 'ikon': Icons.trending_up, 'tip': 'gelir'},
    {'isim': 'Hediye', 'ikon': Icons.card_giftcard, 'tip': 'gelir'},
    {'isim': 'Kira Geliri', 'ikon': Icons.home, 'tip': 'gelir'},
    {'isim': 'Diğer', 'ikon': Icons.add_circle, 'tip': 'gelir'},
  ];

  final List<Map<String, dynamic>> _defaultGiderKategorileri = [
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

  // Dynamic getters for categories from Hive
  List<Map<String, dynamic>> get gelirKategorileri {
    return categories
        .where((cat) => cat.type == 'gelir')
        .map((cat) => {
              'isim': cat.name,
              'ikon': cat.iconData,
              'tip': cat.type,
            })
        .toList();
  }

  List<Map<String, dynamic>> get giderKategorileri {
    return categories
        .where((cat) => cat.type == 'gider')
        .map((cat) => {
              'isim': cat.name,
              'ikon': cat.iconData,
              'tip': cat.type,
            })
        .toList();
  }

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
    final rateService = ExchangeRateService();
    return islemler
        .where((i) =>
            i.tip == 'gelir' &&
            i.tarih.year == now.year &&
            i.tarih.month == now.month)
        .fold(0.0, (sum, i) => sum + rateService.toDisplayCurrency(i.tutar, i.currencyCode));
  }

  double getAylikToplamGider() {
    final now = DateTime.now();
    final rateService = ExchangeRateService();
    return islemler
        .where((i) =>
            i.tip == 'gider' &&
            i.tarih.year == now.year &&
            i.tarih.month == now.month)
        .fold(0.0, (sum, i) => sum + rateService.toDisplayCurrency(i.tutar, i.currencyCode));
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
      // Format: "24 Ocak Cuma"
      final formatted = DateFormat('d MMMM EEEE', 'tr_TR').format(tarih);
      // Capitalize first letter of day name
      final parts = formatted.split(' ');
      if (parts.length >= 3) {
        parts[2] = parts[2][0].toUpperCase() + parts[2].substring(1).toLowerCase();
        return parts.join(' ');
      }
      return formatted;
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
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
            ),
            const SizedBox(height: 20),
            Text(
              'Henüz işlem yok',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'İşlem eklemek için + butonuna tıklayın',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
          ],
        ),
      );
    }

    final groupedIslemler = _gruplanmisIslemler();
    final tarihSiraliAnahtarlar = groupedIslemler.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    // Build a flat list structure: [header, transactions...] for each date
    final List<Map<String, dynamic>> flatItems = [];
    for (var tarih in tarihSiraliAnahtarlar) {
      final gununIslemleri = groupedIslemler[tarih]!;
      // Add header
      flatItems.add({'type': 'header', 'tarih': tarih, 'islemler': gununIslemleri});
      // Add transactions
      for (var islem in gununIslemleri) {
        flatItems.add({'type': 'transaction', 'tarih': tarih, 'islem': islem});
      }
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      itemCount: flatItems.length,
      itemBuilder: (context, index) {
        final item = flatItems[index];
        
        if (item['type'] == 'header') {
          final tarih = item['tarih'] as DateTime;
          final gununIslemleri = item['islemler'] as List<Islem>;
          
          // Calculate daily totals (in display currency)
          final rateService = ExchangeRateService();
          double gunlukToplamGelir = gununIslemleri
              .where((i) => i.tip == 'gelir')
              .fold(0.0, (sum, i) => sum + rateService.toDisplayCurrency(i.tutar, i.currencyCode));
          double gunlukToplamGider = gununIslemleri
              .where((i) => i.tip == 'gider')
              .fold(0.0, (sum, i) => sum + rateService.toDisplayCurrency(i.tutar, i.currencyCode));
          final gunlukToplamBakiye = gunlukToplamGelir - gunlukToplamGider;

          return Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 10, left: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatGunBasligi(tarih),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: FinansAppColors.textDark,
                  ),
                ),
                Text(
                  CurrencyManager().format(gunlukToplamBakiye),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: gunlukToplamBakiye >= 0
                        ? FinansAppColors.incomeGreen
                        : FinansAppColors.expenseRed,
                  ),
                ),
              ],
            ),
          );
        } else {
          final islem = item['islem'] as Islem;
          final originalIndex = islemler.indexOf(islem);
          final pastelBg = FinansAppColors.pastelForCategory(islem.kategori);
          final isLightPastel = pastelBg.computeLuminance() > 0.5;
          final iconColor = isLightPastel ? FinansAppColors.textDark : Colors.white;

          return Dismissible(
            key: ValueKey('${islem.tarih.millisecondsSinceEpoch}_${islem.tutar}_${islem.kategori}_$originalIndex'),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              color: FinansAppColors.expenseRed,
                child: const Icon(Icons.delete_outline, color: Colors.white, size: 28),
              ),
            onDismissed: (direction) {
              if (originalIndex != -1) {
                setState(() => islemler.removeAt(originalIndex));
                _verileriKaydet();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('İşlem silindi'),
                    behavior: SnackBarBehavior.floating,
                    duration: Duration(seconds: 2),
                  ),
                );
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: FinansAppColors.background,
                border: Border(
                  bottom: BorderSide(
                    color: Colors.grey[200]!,
                    width: 1,
                  ),
                ),
              ),
              child: InkWell(
                onTap: () {
                  if (islem.imagePath != null) {
                    _showImageDialog(context, islem.imagePath!);
                  } else if (originalIndex != -1) {
                    _islemDuzenleDialog(context, originalIndex);
                  }
                },
                onLongPress: () {
                  if (originalIndex != -1) _islemDuzenleDialog(context, originalIndex);
                },
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: pastelBg,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          islem.iconData,
                          color: iconColor,
                          size: 22,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            islem.kategori,
                            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: FinansAppColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            islem.aciklama != null && islem.aciklama!.isNotEmpty
                                ? islem.aciklama!
                                : DateFormat('HH:mm').format(islem.tarih),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: FinansAppColors.textGray,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (islem.imagePath != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Icon(Icons.attach_file, color: FinansAppColors.primary, size: 18),
                      ),
                    Text(
                      '${islem.tip == 'gelir' ? '' : '-'}${CurrencyManager().format(ExchangeRateService().toDisplayCurrency(islem.tutar, islem.currencyCode))}',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: islem.tip == 'gelir'
                            ? FinansAppColors.incomeGreen
                            : FinansAppColors.expenseRed,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
      },
    );
  }

  // Veri yükleme
  Future<void> _verileriYukle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final veriString = prefs.getString('islemler');
      
      setState(() {
        if (veriString != null && veriString.isNotEmpty) {
          try {
            final List<dynamic> decodedList = json.decode(veriString);
            islemler = decodedList
                .map((item) {
                  // Convert Map<dynamic, dynamic> to Map<String, dynamic> safely
                  final accountMap = item is Map ? Map<String, dynamic>.from(item) : item as Map<String, dynamic>;
                  return Islem.fromJson(accountMap);
                })
                .toList();
          } catch (e) {
            debugPrint('JSON decode hatası: $e');
            islemler = []; // Hata durumunda boş liste
          }
        } else {
          // Veri yoksa veya null ise boş liste yap
          islemler = [];
        }
      });
    } catch (e) {
      // Hata durumunda boş liste ile devam et
      debugPrint('Veri yükleme hatası: $e');
      setState(() {
        islemler = [];
      });
    } finally {
      setState(() {
        _yukleniyor = false;
      });
    }
  }

  // Arama ekranını göster
  void _showSearch(BuildContext context) {
    showSearch(
      context: context,
      delegate: TransactionSearchDelegate(
        islemler: islemler,
        onEdit: (index) {
          Navigator.pop(context);
          Future.delayed(const Duration(milliseconds: 300), () {
            if (mounted) {
              _islemDuzenleDialog(context, index);
            }
          });
        },
      ),
    );
  }

  // Veri dışa aktarma
  Future<void> _handleExport() async {
    if (islemler.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dışa aktarılacak işlem bulunamadı'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _exporting = true;
    });

    try {
      await ExportService.exportToCSV(islemler);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Veriler başarıyla dışa aktarıldı'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: FinansAppColors.primaryIndigo,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Hata: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _exporting = false;
        });
      }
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
    _accountsBox = Hive.box('accounts');
    _categoriesBox = Hive.box('categories');
    _initializeAccounts();
    _initializeCategories(); // Initialize categories from hardcoded lists
    _verileriYukle().then((_) {
      // Veriler yüklendikten sonra tekrarlayan işlemleri kontrol et
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkRecurringTransactions();
        _updateAccountBalances();
      });
    });
  }

  // Varsayılan hesapları oluştur
  Future<void> _initializeAccounts() async {
    try {
      final existingAccounts = _accountsBox.values.toList();
      
      // Mevcut hesap ID'lerini kontrol et
      final existingAccountIds = <String>{};
      for (var accountData in existingAccounts) {
        try {
          final accountMap = accountData is Map ? Map<String, dynamic>.from(accountData) : accountData as Map<String, dynamic>;
          existingAccountIds.add(accountMap['id'] as String);
        } catch (e) {
          debugPrint('Hesap ID okuma hatası: $e');
        }
      }
      
      // Varsayılan hesapları tanımla
      final defaultAccounts = [
        Account(
          id: 'default_cash',
          name: 'Nakit',
          type: 'Cash',
          balance: 0.0,
          iconCode: Icons.account_balance_wallet.codePoint,
          colorValue: FinansAppColors.incomeGreen.value, // Green
        ),
        Account(
          id: 'credit_1',
          name: 'Kredi Kartı',
          type: 'CreditCard',
          balance: 0.0,
          iconCode: Icons.credit_card.codePoint,
          colorValue: FinansAppColors.expenseRed.value, // Red
        ),
        Account(
          id: 'bank_1',
          name: 'Banka Hesabı',
          type: 'Bank',
          balance: 0.0,
          iconCode: Icons.account_balance.codePoint,
          colorValue: FinansAppColors.primaryIndigo.value, // Indigo
        ),
      ];

      // Eksik hesapları ekle
      bool accountsAdded = false;
      for (var account in defaultAccounts) {
        if (!existingAccountIds.contains(account.id)) {
          await _accountsBox.put(account.id, account.toJson());
          accountsAdded = true;
        }
      }

      // Hesapları yükle
      _loadAccounts();
      
      // Eğer hala hesap yoksa, tüm varsayılan hesapları oluştur
      if (accounts.isEmpty) {
        for (var account in defaultAccounts) {
          await _accountsBox.put(account.id, account.toJson());
        }
        _loadAccounts();
      } else if (accountsAdded) {
        // Yeni hesaplar eklendiyse, bakiyeleri güncelle
        _updateAccountBalances();
      }
    } catch (e) {
      debugPrint('Hesap başlatma hatası: $e');
      // Hata durumunda bile tüm varsayılan hesapları oluşturmaya çalış
      try {
        final defaultAccounts = [
          Account(
            id: 'default_cash',
            name: 'Nakit',
            type: 'Cash',
            balance: 0.0,
            iconCode: Icons.account_balance_wallet.codePoint,
            colorValue: FinansAppColors.incomeGreen.value,
          ),
          Account(
            id: 'credit_1',
            name: 'Kredi Kartı',
            type: 'CreditCard',
            balance: 0.0,
            iconCode: Icons.credit_card.codePoint,
            colorValue: FinansAppColors.expenseRed.value,
          ),
          Account(
            id: 'bank_1',
            name: 'Banka Hesabı',
            type: 'Bank',
            balance: 0.0,
            iconCode: Icons.account_balance.codePoint,
            colorValue: FinansAppColors.primaryIndigo.value,
          ),
        ];
        
        for (var account in defaultAccounts) {
          await _accountsBox.put(account.id, account.toJson());
        }
        _loadAccounts();
      } catch (e2) {
        debugPrint('Acil durum hesap oluşturma hatası: $e2');
      }
    }
  }

  // Hesapları yükle
  void _loadAccounts() {
    try {
      final accountsList = _accountsBox.values.toList();
      setState(() {
        accounts = accountsList
            .map((item) {
              // Convert Map<dynamic, dynamic> to Map<String, dynamic> safely
              final accountMap = item is Map ? Map<String, dynamic>.from(item) : item as Map<String, dynamic>;
              return Account.fromJson(accountMap);
            })
            .toList();
      });
    } catch (e) {
      debugPrint('Hesap yükleme hatası: $e');
    }
  }

  // Kategorileri başlat (migration logic)
  Future<void> _initializeCategories() async {
    try {
      final existingCategories = _categoriesBox.values.toList();
      
      if (existingCategories.isEmpty) {
        // Migrate from hardcoded lists
        final allDefaultCategories = [
          ..._defaultGelirKategorileri,
          ..._defaultGiderKategorileri,
        ];
        
        for (var catData in allDefaultCategories) {
          final category = CategoryItem(
            id: '${catData['tip']}_${catData['isim'].toString().toLowerCase().replaceAll(' ', '_')}',
            name: catData['isim'] as String,
            type: catData['tip'] as String,
            iconCode: (catData['ikon'] as IconData).codePoint,
            colorValue: FinansAppColors.primaryIndigo.value,
          );
          await _categoriesBox.put(category.id, category.toJson());
        }
      }
      
      // Load categories
      _loadCategories();
    } catch (e) {
      debugPrint('Kategori başlatma hatası: $e');
      // Fallback: try to load existing categories
      _loadCategories();
    }
  }

  // Kategorileri yükle
  void _loadCategories() {
    try {
      final categoriesList = _categoriesBox.values.toList();
      setState(() {
        categories = categoriesList
            .map((item) {
              // Convert Map<dynamic, dynamic> to Map<String, dynamic> safely
              final categoryMap = item is Map ? Map<String, dynamic>.from(item) : item as Map<String, dynamic>;
              return CategoryItem.fromJson(categoryMap);
            })
            .toList();
      });
    } catch (e) {
      debugPrint('Kategori yükleme hatası: $e');
      // Fallback to empty list
      setState(() {
        categories = [];
      });
    }
  }

  // Hesap bakiyelerini güncelle (bakiye her zaman TRY olarak saklanır; kur dönüşümü ile)
  void _updateAccountBalances() {
    final rateService = ExchangeRateService();
    final updatedAccounts = accounts.map((account) {
      final accountTransactions = islemler.where((islem) => islem.accountId == account.id).toList();
      double balanceTry = 0.0;
      for (var islem in accountTransactions) {
        final amountTry = rateService.convert(islem.tutar, islem.currencyCode, 'TRY');
        if (islem.tip == 'gelir') {
          balanceTry += amountTry;
        } else {
          balanceTry -= amountTry;
        }
      }
      return account.copyWith(balance: balanceTry);
    }).toList();

    setState(() {
      accounts = updatedAccounts;
    });

    // Güncellenmiş hesapları kaydet
    for (var account in updatedAccounts) {
      _accountsBox.put(account.id, account.toJson());
    }
  }

  // Tekrarlayan işlemleri kontrol et ve gerekirse ekle
  void _checkRecurringTransactions() {
    if (islemler.isEmpty) return;

    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month);
    final List<String> addedTransactions = [];

    // Tüm tekrarlayan işlemleri bul
    final recurringTransactions = islemler.where((islem) => islem.isRecurring).toList();

    for (var originalIslem in recurringTransactions) {
      // Bu ay için bu işlem zaten eklenmiş mi kontrol et
      final alreadyAddedThisMonth = islemler.any((islem) =>
          islem.kategori == originalIslem.kategori &&
          islem.tutar == originalIslem.tutar &&
          islem.tip == originalIslem.tip &&
          islem.isRecurring == false && // Tekrarlayan değil, eklenmiş olan
          DateTime(islem.tarih.year, islem.tarih.month) == currentMonth);

      if (!alreadyAddedThisMonth) {
        // Orijinal işlemin ayını kontrol et
        final originalMonth = DateTime(originalIslem.tarih.year, originalIslem.tarih.month);
        
        // Eğer bu ay yeni bir ay ise ve henüz eklenmemişse ekle
        if (currentMonth.isAfter(originalMonth)) {
          // Yeni işlem oluştur (isRecurring = false, çünkü bu eklenmiş olan)
          final newIslem = Islem(
            kategori: originalIslem.kategori,
            tutar: originalIslem.tutar,
            tip: originalIslem.tip,
            tarih: DateTime(now.year, now.month, originalIslem.tarih.day),
            aciklama: originalIslem.aciklama,
            iconCode: originalIslem.iconCode,
            isRecurring: false, // Eklenen işlem tekrarlayan değil
            accountId: originalIslem.accountId,
            currencyCode: originalIslem.currencyCode,
          );

          setState(() {
            islemler.insert(0, newIslem);
          });
          addedTransactions.add(originalIslem.kategori);
        }
      }
    }

    // Eğer yeni işlemler eklendiyse kaydet ve bildirim göster
    if (addedTransactions.isNotEmpty) {
      _verileriKaydet();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Otomatik işlemler eklendi: ${addedTransactions.join(', ')}',
            ),
            backgroundColor: FinansAppColors.primaryIndigo,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'Tamam',
              textColor: Colors.white,
              onPressed: () {},
            ),
          ),
        );
      }
    }
  }

  Widget _buildHomePage() {
    final theme = Theme.of(context);
    final toplamVarlik = accounts.fold(0.0, (sum, account) => sum + account.balance);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _initializeAccounts();
    });

    return Column(
      children: [
        _buildDashboardHeader(theme, toplamVarlik),
        if (accounts.isNotEmpty) ...[
          SizedBox(
            height: 52,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: accounts.length,
              itemBuilder: (context, i) {
                final account = accounts[i];
                final balance = ExchangeRateService().toDisplayCurrency(account.balance, 'TRY');
                return Container(
                  margin: const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: FinansAppColors.backgroundGray,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(account.iconData, size: 18, color: account.color),
                      const SizedBox(width: 6),
                      Text(
                        account.name,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: FinansAppColors.textDark,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        CurrencyManager().format(balance),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: account.balance >= 0 ? FinansAppColors.incomeGreen : FinansAppColors.expenseRed,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
        Expanded(
          child: _buildGroupedIslemListesi(),
        ),
      ],
    );
  }

  /// Minimalist yellow dashboard panel: Toplam Bakiye + Gelir / Gider
  Widget _buildDashboardHeader(ThemeData theme, double toplamVarlik) {
    final now = DateTime.now();
    final monthName = DateFormat('MMMM', 'tr_TR').format(now);
    final yearStr = DateFormat('y', 'tr_TR').format(now);
    final displayBalance = ExchangeRateService().toDisplayCurrency(toplamVarlik, 'TRY');
    final gelir = getAylikToplamGelir();
    final gider = getAylikToplamGider();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      decoration: const BoxDecoration(
        color: FinansAppColors.primary,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Kişisel Finans',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: FinansAppColors.textDark,
                  ),
                ),
                Text(
                  '$monthName $yearStr',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: FinansAppColors.textDark.withOpacity(0.8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Toplam Bakiye',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: FinansAppColors.textDark.withOpacity(0.85),
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              CurrencyManager().format(displayBalance),
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: FinansAppColors.textDark,
                fontSize: 28,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gelir',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: FinansAppColors.textDark.withOpacity(0.75),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        CurrencyManager().format(gelir),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: FinansAppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gider',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: FinansAppColors.textDark.withOpacity(0.75),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        CurrencyManager().format(gider),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: FinansAppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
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

    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
        title: Text(
          _selectedIndex == 0 
              ? 'Cüzdan' 
              : _selectedIndex == 1 
                  ? 'Analiz' 
                  : 'Borç Defteri',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface,
          ),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: theme.colorScheme.surface,
        iconTheme: IconThemeData(color: theme.colorScheme.onSurface),
        actions: [
          if (_selectedIndex == 0 && !_yukleniyor) ...[
            IconButton(
              icon: const Icon(Icons.settings),
              onPressed: () async {
                final bool? shouldRefresh = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const SettingsPage(),
                  ),
                );
                if (shouldRefresh == true && mounted) {
                  _verileriYukle();
                  _loadAccounts();
                  _loadCategories(); // Reload categories in case they were changed
                } else if (mounted) {
                  // Always reload categories when returning from settings
                  // (in case user navigated to CategoryPage)
                  _loadCategories();
                }
              },
              tooltip: 'Ayarlar',
              color: theme.colorScheme.primary,
            ),
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: () => _showSearch(context),
              tooltip: 'Ara',
              color: theme.colorScheme.primary,
            ),
            _exporting
                ? Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(theme.colorScheme.primary),
                      ),
                    ),
                  )
                : IconButton(
                    icon: const Icon(Icons.upload_file),
                    onPressed: () => _handleExport(),
                    tooltip: 'Verileri Dışa Aktar',
                    color: theme.colorScheme.primary,
                  ),
          ],
        ],
      ),
      drawer: _selectedIndex == 0 ? _buildDrawer(context) : null,
      body: _selectedIndex == 0 
          ? _buildHomePage() 
          : _selectedIndex == 1 
              ? const StatisticsPage() 
              : const DebtPage(),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: theme.brightness == Brightness.dark ? theme.colorScheme.surface : Colors.white,
          border: Border(
            top: BorderSide(
              color: Colors.grey[200]!,
              width: 1,
            ),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _selectedIndex,
          onTap: (index) => setState(() => _selectedIndex = index),
          backgroundColor: Colors.transparent,
          elevation: 0,
          selectedItemColor: FinansAppColors.primary,
          unselectedItemColor: FinansAppColors.textGray,
          selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
          unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.normal,
            fontSize: 12,
          ),
          type: BottomNavigationBarType.fixed,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.list_outlined),
              activeIcon: Icon(Icons.list),
              label: 'İşlemler',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.analytics_outlined),
              activeIcon: Icon(Icons.analytics),
              label: 'Analiz',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.account_balance_wallet_outlined),
              activeIcon: Icon(Icons.account_balance_wallet),
              label: 'Borçlar',
            ),
          ],
        ),
      ),
      floatingActionButton: _selectedIndex == 0 || _selectedIndex == 2
          ? FloatingActionButton(
              onPressed: () {
                if (_selectedIndex == 0) _islemEkleDialog(context);
                else if (_selectedIndex == 2) _borcEkleDialog(context);
              },
              backgroundColor: FinansAppColors.primary,
              foregroundColor: FinansAppColors.textDark,
              elevation: 0,
              child: const Icon(Icons.add, size: 28),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final themeManager = ThemeManager();

    return Drawer(
      backgroundColor: theme.colorScheme.surface,
      child: Column(
        children: [
          // Drawer Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 60, bottom: 24),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary,
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.account_balance_wallet,
                    size: 48,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Cüzdan',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: -0.5,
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
            leading: Icon(Icons.home_outlined, color: theme.colorScheme.primary),
            title: Text(
              'Ana Sayfa',
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: theme.colorScheme.onSurface,
              ),
            ),
            onTap: () {
              Navigator.pop(context);
              setState(() {
                _selectedIndex = 0;
              });
            },
          ),
          ListTile(
            leading: Icon(Icons.analytics_outlined, color: theme.colorScheme.primary),
            title: Text(
              'Analiz',
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: theme.colorScheme.onSurface,
              ),
            ),
            onTap: () {
              Navigator.pop(context);
              setState(() {
                _selectedIndex = 1;
              });
            },
          ),
          ListTile(
            leading: Icon(Icons.account_balance_wallet_outlined, color: theme.colorScheme.primary),
            title: Text(
              'Borçlar',
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: theme.colorScheme.onSurface,
              ),
            ),
            onTap: () {
              Navigator.pop(context);
              setState(() {
                _selectedIndex = 2;
              });
            },
          ),
          const Divider(),
          // Karanlık Mod Toggle
          ListTile(
            leading: Icon(
              isDark ? Icons.dark_mode : Icons.light_mode,
              color: theme.colorScheme.primary,
            ),
            title: Text(
              'Karanlık Mod',
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: theme.colorScheme.onSurface,
              ),
            ),
            trailing: Switch(
              value: isDark,
              onChanged: (value) {
                themeManager.setTheme(value);
              },
              activeColor: theme.colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }

  void _islemEkleDialog(BuildContext context) async {
    // CRITICAL FIX: Check Hive box directly and create default accounts BEFORE showing dialog
    if (_accountsBox.isEmpty) {
      // Immediately create all default accounts
      final defaultCashAccount = Account(
        id: 'default_cash',
        name: 'Nakit',
        type: 'Cash',
        balance: 0.0,
        iconCode: Icons.account_balance_wallet.codePoint,
        colorValue: FinansAppColors.incomeGreen.value, // Green
      );
      
      final defaultCreditAccount = Account(
        id: 'credit_1',
        name: 'Kredi Kartı',
        type: 'CreditCard',
        balance: 0.0,
        iconCode: Icons.credit_card.codePoint,
        colorValue: FinansAppColors.expenseRed.value, // Red
      );
      
      final defaultBankAccount = Account(
        id: 'bank_1',
        name: 'Banka Hesabı',
        type: 'Bank',
        balance: 0.0,
        iconCode: Icons.account_balance.codePoint,
        colorValue: FinansAppColors.primaryIndigo.value, // Indigo
      );
      
      // Save all accounts to Hive box synchronously
      await _accountsBox.put(defaultCashAccount.id, defaultCashAccount.toJson());
      await _accountsBox.put(defaultCreditAccount.id, defaultCreditAccount.toJson());
      await _accountsBox.put(defaultBankAccount.id, defaultBankAccount.toJson());
      
      // Reload accounts list
      _loadAccounts();
    }
    
    // Ensure accounts list is populated
    if (accounts.isEmpty) {
      _loadAccounts();
    }
    
    // Final check: if still empty, reload from box
    if (accounts.isEmpty && _accountsBox.values.isNotEmpty) {
      _loadAccounts();
    }

    String? secilenKategori;
    int? secilenIconCode;
    int secilenTipIndex = 1; // 0: Gelir, 1: Gider
    bool isRecurring = false; // Her ay tekrarla
    String? selectedImagePath; // Seçilen resim yolu
    // Seçilen hesap - Always use first account from box, never null
    // Safe initialization: Get from Hive box directly, then fallback to accounts list
    String? selectedAccountId;
    if (_accountsBox.values.isNotEmpty) {
      try {
        final firstAccount = _accountsBox.values.first;
        final accountMap = firstAccount is Map ? Map<String, dynamic>.from(firstAccount) : firstAccount as Map<String, dynamic>;
        selectedAccountId = accountMap['id'] as String;
      } catch (e) {
        debugPrint('Account ID extraction error: $e');
        selectedAccountId = accounts.isNotEmpty ? accounts.first.id : 'default_cash';
      }
    } else if (accounts.isNotEmpty) {
      selectedAccountId = accounts.first.id;
    } else {
      selectedAccountId = 'default_cash'; // Fallback to default ID
    }
    String selectedCurrencyCode = ExchangeRateService.isConvertible(CurrencyManager().currencyCode)
        ? CurrencyManager().currencyCode
        : 'TRY';
    final tutarController = TextEditingController();
    final aciklamaController = TextEditingController();
    final ImagePicker _imagePicker = ImagePicker();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      backgroundColor: FinansAppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          height: MediaQuery.of(context).size.height * 0.85,
          decoration: const BoxDecoration(
            color: FinansAppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Sarı üst şerit + Başlık (flat)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 16),
                decoration: const BoxDecoration(
                  color: FinansAppColors.primary,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Yeni İşlem',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: FinansAppColors.textDark,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: FinansAppColors.textDark),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 20,
                    bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
              // Gelir / Gider seçimi (düz, pastel)
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setModalState(() {
                          secilenTipIndex = 0;
                          secilenKategori = null;
                          secilenIconCode = null;
                        });
                      },
                      child: Container(
                        height: 56,
                        decoration: BoxDecoration(
                          color: secilenTipIndex == 0
                              ? FinansAppColors.incomeGreen.withOpacity(0.2)
                              : FinansAppColors.backgroundGray,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: secilenTipIndex == 0
                                ? FinansAppColors.incomeGreen
                                : Colors.grey[300]!,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.trending_up,
                              color: secilenTipIndex == 0
                                  ? FinansAppColors.incomeGreen
                                  : FinansAppColors.textGray,
                              size: 22,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Gelir',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: secilenTipIndex == 0
                                    ? FinansAppColors.textDark
                                    : FinansAppColors.textGray,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setModalState(() {
                          secilenTipIndex = 1;
                          secilenKategori = null;
                          secilenIconCode = null;
                        });
                      },
                      child: Container(
                        height: 56,
                        decoration: BoxDecoration(
                          color: secilenTipIndex == 1
                              ? FinansAppColors.expenseRed.withOpacity(0.2)
                              : FinansAppColors.backgroundGray,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: secilenTipIndex == 1
                                ? FinansAppColors.expenseRed
                                : Colors.grey[300]!,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.trending_down,
                              color: secilenTipIndex == 1
                                  ? FinansAppColors.expenseRed
                                  : FinansAppColors.textGray,
                              size: 22,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Gider',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: secilenTipIndex == 1
                                    ? FinansAppColors.textDark
                                    : FinansAppColors.textGray,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Kategori grid
              SizedBox(
                height: 220,
                child: _buildKategoriGrid(
                  secilenTipIndex == 0 ? gelirKategorileri : giderKategorileri,
                  secilenKategori,
                  secilenIconCode,
                  (kategori, iconCode) {
                    setModalState(() {
                      secilenKategori = kategori;
                      secilenIconCode = iconCode;
                    });
                  },
                  secilenTipIndex == 0 ? FinansAppColors.incomeGreen : FinansAppColors.expenseRed,
                ),
              ),
              const SizedBox(height: 20),

              // Kompakt Input Alanları - Hesap, Tutar ve Açıklama
              // Hesap Seçimi (Kompakt)
              Builder(
                builder: (context) {
                  // Reload accounts if empty
                  if (accounts.isEmpty && _accountsBox.values.isNotEmpty) {
                    _loadAccounts();
                  }
                  
                  // Get account list from Hive box directly if accounts list is still empty
                  final accountList = accounts.isNotEmpty 
                      ? accounts 
                      : _accountsBox.values.map((item) {
                          final accountMap = item is Map ? Map<String, dynamic>.from(item) : item as Map<String, dynamic>;
                          return Account.fromJson(accountMap);
                        }).toList();
                  
                  // Ensure selectedAccountId is never null - use first account from box
                  String? safeSelectedAccountId = selectedAccountId;
                  if (safeSelectedAccountId == null) {
                    if (accountList.isNotEmpty) {
                      safeSelectedAccountId = accountList.first.id;
                    } else if (_accountsBox.values.isNotEmpty) {
                      try {
                        final firstAccount = _accountsBox.values.first;
                        final accountMap = firstAccount is Map ? Map<String, dynamic>.from(firstAccount) : firstAccount as Map<String, dynamic>;
                        safeSelectedAccountId = accountMap['id'] as String;
                      } catch (e) {
                        safeSelectedAccountId = 'default_cash';
                      }
                    } else {
                      safeSelectedAccountId = 'default_cash';
                    }
                  }
                  
                  // Update selectedAccountId if it's null to ensure it's never null
                  if (selectedAccountId == null) {
                    selectedAccountId = safeSelectedAccountId;
                  }
                  
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Hesap ve Tutar yan yana (taşma olmaması için Expanded)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: safeSelectedAccountId,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: 'Hesap *',
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                prefixIcon: const Icon(Icons.account_balance_wallet, size: 20),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.grey[300]!),
                                ),
                                filled: true,
                                fillColor: FinansAppColors.backgroundGray,
                              ),
                              items: accountList.map((account) {
                                return DropdownMenuItem<String>(
                                  value: account.id,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(account.iconData, color: account.color, size: 18),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          account.name,
                                          style: const TextStyle(fontSize: 14),
                                          overflow: TextOverflow.ellipsis,
                                          maxLines: 1,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                              onChanged: (value) {
                                setModalState(() {
                                  selectedAccountId = value ?? safeSelectedAccountId;
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: tutarController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(
                                labelText: 'Tutar (${CurrencyManager().symbol})',
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                prefixIcon: const Icon(Icons.currency_lira, size: 20),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.grey[300]!),
                                ),
                                filled: true,
                                fillColor: FinansAppColors.backgroundGray,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Para birimi
                      Row(
                        children: [
                          Icon(Icons.attach_money, size: 20, color: FinansAppColors.textGray),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Para birimi:',
                              style: TextStyle(fontSize: 14, color: FinansAppColors.textGray),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<String>(
                              value: selectedCurrencyCode,
                              isExpanded: true,
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.grey[300]!),
                                ),
                                filled: true,
                                fillColor: FinansAppColors.backgroundGray,
                              ),
                              items: const [
                                DropdownMenuItem(value: 'TRY', child: Text('₺ TRY')),
                                DropdownMenuItem(value: 'USD', child: Text('\$ USD')),
                                DropdownMenuItem(value: 'EUR', child: Text('€ EUR')),
                              ],
                              onChanged: (value) {
                                if (value != null) setModalState(() => selectedCurrencyCode = value);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Açıklama (Kompakt)
                      TextField(
                        controller: aciklamaController,
                        decoration: InputDecoration(
                          labelText: 'Açıklama (opsiyonel)',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          prefixIcon: const Icon(Icons.description, size: 20),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.grey[300]!),
                          ),
                          filled: true,
                          fillColor: FinansAppColors.backgroundGray,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              // Fiş / Fotoğraf
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: FinansAppColors.backgroundGray,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.camera_alt,
                          color: selectedImagePath != null
                              ? FinansAppColors.primary
                              : FinansAppColors.textGray,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Fiş / Fotoğraf Ekle',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: FinansAppColors.textDark,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        if (selectedImagePath != null)
                          Container(
                            margin: const EdgeInsets.only(right: 8),
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: FinansAppColors.primary,
                                width: 2,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                File(selectedImagePath!),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        IconButton(
                          icon: Icon(
                            selectedImagePath != null ? Icons.delete_outline : Icons.add_photo_alternate,
                            color: FinansAppColors.primary,
                          ),
                            onPressed: () {
                              if (selectedImagePath != null) {
                                setModalState(() {
                                  selectedImagePath = null;
                                });
                              } else {
                                _showImagePickerBottomSheet(
                                  context,
                                  setModalState,
                                  _imagePicker,
                                  (path) {
                                    setModalState(() {
                                      selectedImagePath = path;
                                    });
                                  },
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              
              // Her Ay Tekrarla
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: FinansAppColors.backgroundGray,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.repeat,
                          color: isRecurring ? FinansAppColors.primary : FinansAppColors.textGray,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Her Ay Tekrarla',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: FinansAppColors.textDark,
                              ),
                            ),
                            Text(
                              'Bu işlem her ay otomatik eklenecek',
                              style: TextStyle(
                                fontSize: 12,
                                color: FinansAppColors.textGray,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Switch(
                      value: isRecurring,
                      onChanged: (value) {
                        setModalState(() {
                          isRecurring = value;
                        });
                      },
                      activeColor: FinansAppColors.primary,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // Kaydet
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                    onPressed: () async {
                      // Form Validation
                      if (secilenKategori == null || secilenIconCode == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Lütfen bir kategori seçin'),
                            backgroundColor: FinansAppColors.primary,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                        return;
                      }

                      if (tutarController.text.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Lütfen tutar girin'),
                            backgroundColor: FinansAppColors.primary,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                        return;
                      }

                      // Account Validation - Silent Fix: Ensure account exists
                      String? finalAccountId = selectedAccountId;
                      
                      // If no account selected or accounts list is empty, get from Hive box directly
                      if (finalAccountId == null || finalAccountId.isEmpty || _accountsBox.isEmpty) {
                        // Silently create all default accounts if box is empty
                        if (_accountsBox.isEmpty) {
                          final defaultCashAccount = Account(
                            id: 'default_cash',
                            name: 'Nakit',
                            type: 'Cash',
                            balance: 0.0,
                            iconCode: Icons.account_balance_wallet.codePoint,
                            colorValue: FinansAppColors.incomeGreen.value,
                          );
                          
                          final defaultCreditAccount = Account(
                            id: 'credit_1',
                            name: 'Kredi Kartı',
                            type: 'CreditCard',
                            balance: 0.0,
                            iconCode: Icons.credit_card.codePoint,
                            colorValue: FinansAppColors.expenseRed.value,
                          );
                          
                          final defaultBankAccount = Account(
                            id: 'bank_1',
                            name: 'Banka Hesabı',
                            type: 'Bank',
                            balance: 0.0,
                            iconCode: Icons.account_balance.codePoint,
                            colorValue: FinansAppColors.primaryIndigo.value,
                          );
                          
                          await _accountsBox.put(defaultCashAccount.id, defaultCashAccount.toJson());
                          await _accountsBox.put(defaultCreditAccount.id, defaultCreditAccount.toJson());
                          await _accountsBox.put(defaultBankAccount.id, defaultBankAccount.toJson());
                          _loadAccounts();
                        }
                        
                        // Use first account from box
                        if (_accountsBox.values.isNotEmpty) {
                          try {
                            final firstAccount = _accountsBox.values.first;
                            final accountMap = firstAccount is Map ? Map<String, dynamic>.from(firstAccount) : firstAccount as Map<String, dynamic>;
                            finalAccountId = accountMap['id'] as String;
                          } catch (e) {
                            finalAccountId = accounts.isNotEmpty ? accounts.first.id : 'default_cash';
                          }
                        } else if (accounts.isNotEmpty) {
                          finalAccountId = accounts.first.id;
                        } else {
                          finalAccountId = 'default_cash'; // Fallback
                        }
                      }
                      
                      // Verify account exists in box, if not use first available
                      final accountExistsInBox = _accountsBox.values.any((item) {
                        try {
                          final accountMap = item is Map ? Map<String, dynamic>.from(item) : item as Map<String, dynamic>;
                          return accountMap['id'] == finalAccountId;
                        } catch (e) {
                          return false;
                        }
                      });
                      
                      if (!accountExistsInBox && _accountsBox.values.isNotEmpty) {
                        // Silently use first account from box
                        try {
                          final firstAccount = _accountsBox.values.first;
                          final accountMap = firstAccount is Map ? Map<String, dynamic>.from(firstAccount) : firstAccount as Map<String, dynamic>;
                          finalAccountId = accountMap['id'] as String;
                        } catch (e) {
                          finalAccountId = accounts.isNotEmpty ? accounts.first.id : 'default_cash';
                        }
                      }

                      // Parse Amount
                      final tutar = double.tryParse(tutarController.text.replaceAll(',', '.'));
                      if (tutar == null || tutar <= 0) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Lütfen geçerli bir tutar girin'),
                            backgroundColor: FinansAppColors.expenseRed,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                        return;
                      }

                      try {
                        final tip = secilenTipIndex == 0 ? 'gelir' : 'gider';

                        // Create and add transaction
                        final yeniIslem = Islem(
                          kategori: secilenKategori!,
                          tutar: tutar,
                          tip: tip,
                          tarih: DateTime.now(),
                          aciklama: aciklamaController.text.isEmpty 
                              ? null 
                              : aciklamaController.text,
                          iconCode: secilenIconCode,
                          isRecurring: isRecurring,
                          imagePath: selectedImagePath,
                          accountId: finalAccountId,
                          currencyCode: selectedCurrencyCode,
                        );

                        // Add to list
                        setState(() {
                          islemler.insert(0, yeniIslem);
                        });

                        // Save to Hive/SharedPreferences
                        await _verileriKaydet();
                        
                        // Update account balances
                        _updateAccountBalances();

                        // Close dialog
                        if (context.mounted) {
                          Navigator.of(context).pop();
                          
                          // Show success message
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('İşlem başarıyla kaydedildi'),
                              backgroundColor: tip == 'gelir'
                                  ? FinansAppColors.incomeGreen
                                  : FinansAppColors.expenseRed,
                              behavior: SnackBarBehavior.floating,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        }
                      } catch (e) {
                        debugPrint('İşlem kaydetme hatası: $e');
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Hata: ${e.toString()}'),
                              backgroundColor: Colors.red,
                              behavior: SnackBarBehavior.floating,
                              duration: const Duration(seconds: 3),
                            ),
                          );
                        }
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: FinansAppColors.primary,
                      foregroundColor: FinansAppColors.textDark,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Kaydet',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    ],  // outer Column children
    ),
    ),  // Container
    ),  // StatefulBuilder
    );
  }

  // Tam ekran resim gösterici dialog
  void _showImageDialog(BuildContext context, String imagePath) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                child: Image.file(
                  File(imagePath),
                  fit: BoxFit.contain,
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
                onPressed: () => Navigator.pop(context),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Resim seçici bottom sheet
  void _showImagePickerBottomSheet(
    BuildContext context,
    StateSetter setModalState,
    ImagePicker imagePicker,
    Function(String) onImageSelected,
  ) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Fotoğraf Seç',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildImagePickerOption(
                  context,
                  Icons.camera_alt,
                  'Kamera',
                  FinansAppColors.primaryIndigo,
                  () async {
                    Navigator.pop(context);
                    final XFile? image = await imagePicker.pickImage(
                      source: ImageSource.camera,
                    );
                    if (image != null) {
                      onImageSelected(image.path);
                    }
                  },
                ),
                _buildImagePickerOption(
                  context,
                  Icons.photo_library,
                  'Galeri',
                  FinansAppColors.primaryIndigo,
                  () async {
                    Navigator.pop(context);
                    final XFile? image = await imagePicker.pickImage(
                      source: ImageSource.gallery,
                    );
                    if (image != null) {
                      onImageSelected(image.path);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePickerOption(
    BuildContext context,
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 48, color: color),
            const SizedBox(height: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Borç/Alacak Ekleme Dialog'u
  void _borcEkleDialog(BuildContext context) {
    String selectedType = 'Borrowed'; // 'Lent' or 'Borrowed'
    DateTime? selectedDate;
    final personController = TextEditingController();
    final amountController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 16,
            right: 16,
            top: 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Yeni Borç/Alacak',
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

              // Tip Seçimi (Borç/Alacak)
              Container(
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setModalState(() {
                            selectedType = 'Borrowed';
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: selectedType == 'Borrowed' 
                                ? FinansAppColors.expenseRed 
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.trending_down,
                                color: selectedType == 'Borrowed' 
                                    ? Colors.white 
                                    : Colors.grey[700],
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Borç',
                                style: TextStyle(
                                  color: selectedType == 'Borrowed' 
                                      ? Colors.white 
                                      : Colors.grey[700],
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setModalState(() {
                            selectedType = 'Lent';
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: selectedType == 'Lent' 
                                ? FinansAppColors.incomeGreen 
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.trending_up,
                                color: selectedType == 'Lent' 
                                    ? Colors.white 
                                    : Colors.grey[700],
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Alacak',
                                style: TextStyle(
                                  color: selectedType == 'Lent' 
                                      ? Colors.white 
                                      : Colors.grey[700],
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Kişi Adı
              TextField(
                controller: personController,
                decoration: InputDecoration(
                  labelText: 'Kişi Adı',
                  prefixIcon: const Icon(Icons.person),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
              ),
              const SizedBox(height: 16),

              // Tutar
              TextField(
                controller: amountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Tutar (${CurrencyManager().symbol})',
                  prefixIcon: const Icon(Icons.currency_lira),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
              ),
              const SizedBox(height: 16),

              // Vade Tarihi
              InkWell(
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now(),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 3650)),
                    locale: const Locale('tr', 'TR'),
                  );
                  if (date != null) {
                    setModalState(() {
                      selectedDate = date;
                    });
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey[300]!),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_today, color: FinansAppColors.textGray),
                      const SizedBox(width: 12),
                      Text(
                        selectedDate == null
                            ? 'Vade Tarihi Seç'
                            : DateFormat('d MMMM yyyy', 'tr_TR').format(selectedDate!),
                        style: TextStyle(
                          fontSize: 16,
                          color: selectedDate == null 
                              ? FinansAppColors.textGray 
                              : FinansAppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Kaydet Butonu
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    if (personController.text.isNotEmpty && 
                        amountController.text.isNotEmpty && 
                        selectedDate != null) {
                      final tutar = double.tryParse(amountController.text.replaceAll(',', '.'));
                      if (tutar != null && tutar > 0) {
                        final newDebt = DebtItem(
                          id: DateTime.now().millisecondsSinceEpoch.toString(),
                          personName: personController.text,
                          amount: tutar,
                          type: selectedType,
                          dueDate: selectedDate!,
                          isPaid: false,
                        );

                        // Hive box'a kaydet
                        final debtsBox = Hive.box('debts');
                        debtsBox.put(newDebt.id, newDebt.toJson());

                        Navigator.pop(context);
                        // DebtPage'i yenile (eğer açıksa)
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${selectedType == 'Lent' ? 'Alacak' : 'Borç'} eklendi'),
                              backgroundColor: selectedType == 'Lent' 
                                  ? FinansAppColors.incomeGreen 
                                  : FinansAppColors.expenseRed,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Lütfen geçerli bir tutar girin'),
                            backgroundColor: Colors.orange,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Lütfen tüm alanları doldurun'),
                          backgroundColor: Colors.orange,
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: selectedType == 'Lent' 
                        ? FinansAppColors.incomeGreen 
                        : FinansAppColors.expenseRed,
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
    );
  }

  // Kategori Grid Widget'ı
  Widget _buildKategoriGrid(
    List<Map<String, dynamic>> kategoriler,
    String? secilenKategori,
    int? secilenIconCode,
    Function(String, int) onKategoriSecildi,
    Color tipRengi,
  ) {
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 0.75, // Daha yüksek butonlar için küçültüldü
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
              color: secili ? tipRengi.withOpacity(0.2) : FinansAppColors.backgroundGray,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: secili ? tipRengi : Colors.grey[300]!,
                width: secili ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: secili ? tipRengi : Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    color: secili ? Colors.white : FinansAppColors.textGray,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  kategoriAdi,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: secili ? FontWeight.w600 : FontWeight.w500,
                    color: secili ? tipRengi : FinansAppColors.textGray,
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
    bool isRecurring = mevcutIslem.isRecurring;
    String? selectedImagePath = mevcutIslem.imagePath;
    String? selectedAccountId = mevcutIslem.accountId.isNotEmpty 
        ? mevcutIslem.accountId 
        : (accounts.isNotEmpty ? accounts.first.id : null);
    final tutarController = TextEditingController(text: mevcutIslem.tutar.toString());
    final aciklamaController = TextEditingController(text: mevcutIslem.aciklama ?? '');
    String selectedCurrencyCodeEdit = ExchangeRateService.isConvertible(mevcutIslem.currencyCode)
        ? mevcutIslem.currencyCode
        : 'TRY';
    final ImagePicker _imagePicker = ImagePicker();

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
                    labelText: 'Tutar (${CurrencyManager().symbol})',
                    prefixIcon: const Icon(Icons.currency_lira),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
                const SizedBox(height: 12),
                // Para birimi
                DropdownButtonFormField<String>(
                  value: selectedCurrencyCodeEdit,
                  decoration: InputDecoration(
                    labelText: 'Para birimi',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                  items: const [
                    DropdownMenuItem(value: 'TRY', child: Text('₺ TRY')),
                    DropdownMenuItem(value: 'USD', child: Text('\$ USD')),
                    DropdownMenuItem(value: 'EUR', child: Text('€ EUR')),
                  ],
                  onChanged: (value) {
                    if (value != null) setModalState(() => selectedCurrencyCodeEdit = value);
                  },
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
                const SizedBox(height: 16),
                
                // Fiş/Fotoğraf Ekle Butonu
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.camera_alt,
                            color: selectedImagePath != null 
                                ? FinansAppColors.primaryIndigo 
                                : Colors.grey[600],
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Fiş/Fotoğraf Ekle',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: FinansAppColors.textDark,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          if (selectedImagePath != null)
                            GestureDetector(
                              onTap: () => _showImageDialog(context, selectedImagePath!),
                              child: Container(
                                margin: const EdgeInsets.only(right: 8),
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: FinansAppColors.primaryIndigo,
                                    width: 2,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: Image.file(
                                    File(selectedImagePath!),
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                            ),
                          IconButton(
                            icon: Icon(
                              selectedImagePath != null ? Icons.delete_outline : Icons.add_photo_alternate,
                              color: FinansAppColors.primaryIndigo,
                            ),
                            onPressed: () {
                              if (selectedImagePath != null) {
                                setModalState(() {
                                  selectedImagePath = null;
                                });
                              } else {
                                _showImagePickerBottomSheet(
                                  context,
                                  setModalState,
                                  _imagePicker,
                                  (path) {
                                    setModalState(() {
                                      selectedImagePath = path;
                                    });
                                  },
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                
                // Her Ay Tekrarla Switch
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.repeat,
                            color: isRecurring ? FinansAppColors.primaryIndigo : Colors.grey[600],
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Her Ay Tekrarla',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: FinansAppColors.textDark,
                                ),
                              ),
                              Text(
                                'Bu işlem her ay otomatik eklenecek',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: FinansAppColors.textGray,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Switch(
                        value: isRecurring,
                        onChanged: (value) {
                          setModalState(() {
                            isRecurring = value;
                          });
                        },
                        activeColor: FinansAppColors.primaryIndigo,
                      ),
                    ],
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
                              isRecurring: isRecurring,
                              imagePath: selectedImagePath,
                              accountId: selectedAccountId ?? accounts.first.id,
                              currencyCode: selectedCurrencyCodeEdit,
                            );
                          });
                          _verileriKaydet();
                          _updateAccountBalances();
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

  // Kategori bazında gider dağılımını hesapla (görüntüleme para biriminde)
  Map<String, double> _kategoriGiderleri() {
    final rateService = ExchangeRateService();
    final Map<String, double> kategoriGiderleri = {};
    for (var islem in islemler) {
      if (islem.tip == 'gider') {
        final amount = rateService.toDisplayCurrency(islem.tutar, islem.currencyCode);
        kategoriGiderleri[islem.kategori] = (kategoriGiderleri[islem.kategori] ?? 0) + amount;
      }
    }
    return kategoriGiderleri;
  }

  double _getToplamGider() {
    final rateService = ExchangeRateService();
    return islemler
        .where((i) => i.tip == 'gider')
        .fold(0.0, (sum, i) => sum + rateService.toDisplayCurrency(i.tutar, i.currencyCode));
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
                    'Toplam Gider: ${CurrencyManager().format(toplamGider)}',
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
              CurrencyManager().format(entry.value),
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

// Account Model
class Account {
  final String id;
  final String name;
  final String type; // 'Cash', 'Bank', 'CreditCard'
  final double balance;
  final int iconCode;
  final int colorValue; // Color value as int

  Account({
    required this.id,
    required this.name,
    required this.type,
    this.balance = 0.0,
    int? iconCode,
    int? colorValue,
  }) : iconCode = iconCode ?? Icons.account_balance_wallet.codePoint,
       colorValue = colorValue ?? FinansAppColors.incomeGreen.value;

  IconData get iconData => IconData(iconCode, fontFamily: 'MaterialIcons');
  Color get color => Color(colorValue);

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'balance': balance,
      'iconCode': iconCode,
      'colorValue': colorValue,
    };
  }

  factory Account.fromJson(Map<dynamic, dynamic> json) {
    // Convert Map<dynamic, dynamic> to Map<String, dynamic> safely
    final safeJson = Map<String, dynamic>.from(json);
    return Account(
      id: safeJson['id'] as String,
      name: safeJson['name'] as String,
      type: safeJson['type'] as String,
      balance: (safeJson['balance'] as num?)?.toDouble() ?? 0.0,
      iconCode: safeJson['iconCode'] as int? ?? Icons.account_balance_wallet.codePoint,
      colorValue: safeJson['colorValue'] as int? ?? FinansAppColors.incomeGreen.value,
    );
  }

  Account copyWith({
    String? id,
    String? name,
    String? type,
    double? balance,
    int? iconCode,
    int? colorValue,
  }) {
    return Account(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      balance: balance ?? this.balance,
      iconCode: iconCode ?? this.iconCode,
      colorValue: colorValue ?? this.colorValue,
    );
  }
}

// Category Model for Hive Storage
class CategoryItem {
  final String id;
  final String name;
  final String type; // 'gelir' or 'gider'
  final int iconCode;
  final int colorValue; // Color value as int

  CategoryItem({
    required this.id,
    required this.name,
    required this.type,
    int? iconCode,
    int? colorValue,
  }) : iconCode = iconCode ?? Icons.category.codePoint,
       colorValue = colorValue ?? FinansAppColors.primaryIndigo.value;

  IconData get iconData {
    try {
      return IconData(iconCode, fontFamily: 'MaterialIcons');
    } catch (e) {
      // Fallback to default icon if invalid
      return Icons.category;
    }
  }
  
  Color get color => Color(colorValue);

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'iconCode': iconCode,
      'colorValue': colorValue,
    };
  }

  factory CategoryItem.fromJson(Map<dynamic, dynamic> json) {
    // Convert Map<dynamic, dynamic> to Map<String, dynamic> safely
    final safeJson = Map<String, dynamic>.from(json);
    return CategoryItem(
      id: safeJson['id'] as String,
      name: safeJson['name'] as String,
      type: safeJson['type'] as String,
      iconCode: safeJson['iconCode'] as int? ?? Icons.category.codePoint,
      colorValue: safeJson['colorValue'] as int? ?? FinansAppColors.primaryIndigo.value,
    );
  }

  CategoryItem copyWith({
    String? id,
    String? name,
    String? type,
    int? iconCode,
    int? colorValue,
  }) {
    return CategoryItem(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      iconCode: iconCode ?? this.iconCode,
      colorValue: colorValue ?? this.colorValue,
    );
  }
}

class Islem {
  final String kategori;
  final double tutar;
  final String tip; // 'gelir' veya 'gider'
  final DateTime tarih;
  final String? aciklama;
  final int iconCode; // IconData'nın codePoint değeri
  final bool isRecurring; // Tekrarlayan işlem mi?
  final String? imagePath; // Ekli resim yolu
  final String accountId; // Hangi hesaba ait
  /// İşlemin para birimi: TRY, USD, EUR (TCMB kurlarıyla dönüşüm)
  final String currencyCode;

  Islem({
    required this.kategori,
    required this.tutar,
    required this.tip,
    required this.tarih,
    this.aciklama,
    int? iconCode,
    this.isRecurring = false,
    this.imagePath,
    required this.accountId,
    this.currencyCode = 'TRY',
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
      'isRecurring': isRecurring,
      'imagePath': imagePath,
      'accountId': accountId,
      'currencyCode': currencyCode,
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
      isRecurring: json['isRecurring'] as bool? ?? false,
      imagePath: json['imagePath'] as String?,
      accountId: json['accountId'] as String? ?? '', // Backward compatibility
      currencyCode: json['currencyCode'] as String? ?? 'TRY',
    );
  }

  // IconData'yı codePoint'ten oluştur
  IconData get iconData => IconData(iconCode, fontFamily: 'MaterialIcons');
}

class DebtItem {
  final String id;
  final String personName;
  final double amount;
  final String type; // 'Lent' or 'Borrowed'
  final DateTime dueDate;
  final bool isPaid;

  DebtItem({
    required this.id,
    required this.personName,
    required this.amount,
    required this.type,
    required this.dueDate,
    this.isPaid = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'personName': personName,
      'amount': amount,
      'type': type,
      'dueDate': dueDate.toIso8601String(),
      'isPaid': isPaid,
    };
  }

  factory DebtItem.fromJson(Map<String, dynamic> json) {
    return DebtItem(
      id: json['id'] as String,
      personName: json['personName'] as String,
      amount: (json['amount'] as num).toDouble(),
      type: json['type'] as String,
      dueDate: DateTime.parse(json['dueDate'] as String),
      isPaid: json['isPaid'] as bool? ?? false,
    );
  }
}

// Filter Model
class TransactionFilter {
  String? searchQuery;
  DateTime? startDate;
  DateTime? endDate;
  String? selectedCategory;
  String? transactionType; // 'all', 'gelir', 'gider'
  String? sortBy; // 'date_newest', 'date_oldest', 'amount_highest', 'amount_lowest'

  TransactionFilter({
    this.searchQuery,
    this.startDate,
    this.endDate,
    this.selectedCategory,
    this.transactionType = 'all',
    this.sortBy = 'date_newest',
  });
}

// Search Delegate
class TransactionSearchDelegate extends SearchDelegate<List<Islem>> {
  final List<Islem> islemler;
  final Function(int) onEdit;
  TransactionFilter _filter = TransactionFilter();

  TransactionSearchDelegate({
    required this.islemler,
    required this.onEdit,
  });

  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          icon: const Icon(Icons.clear),
          onPressed: () {
            query = '';
            showResults(context);
          },
        ),
      IconButton(
        icon: const Icon(Icons.tune),
        onPressed: () => _showFilterBottomSheet(context),
        tooltip: 'Filtrele',
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () => close(context, []),
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    _filter.searchQuery = query;
    final filtered = _applyFilters();
    return _buildResultsList(context, filtered);
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    if (query.isEmpty) {
      return _buildRecentSearches(context);
    }
    _filter.searchQuery = query;
    final filtered = _applyFilters();
    return _buildResultsList(context, filtered);
  }

  List<Islem> _applyFilters() {
    List<Islem> filtered = List.from(islemler);

    // Search query filter
    if (_filter.searchQuery != null && _filter.searchQuery!.isNotEmpty) {
      final query = _filter.searchQuery!.toLowerCase();
      filtered = filtered.where((islem) {
        final matchesTitle = islem.aciklama?.toLowerCase().contains(query) ?? false;
        final matchesCategory = islem.kategori.toLowerCase().contains(query);
        final matchesAmount = islem.tutar.toStringAsFixed(2).contains(query);
        return matchesTitle || matchesCategory || matchesAmount;
      }).toList();
    }

    // Date range filter
    if (_filter.startDate != null) {
      filtered = filtered.where((islem) => islem.tarih.isAfter(_filter.startDate!.subtract(const Duration(days: 1))) || 
                                            islem.tarih.isAtSameMomentAs(_filter.startDate!)).toList();
    }
    if (_filter.endDate != null) {
      filtered = filtered.where((islem) => islem.tarih.isBefore(_filter.endDate!.add(const Duration(days: 1))) || 
                                            islem.tarih.isAtSameMomentAs(_filter.endDate!)).toList();
    }

    // Category filter
    if (_filter.selectedCategory != null && _filter.selectedCategory!.isNotEmpty) {
      filtered = filtered.where((islem) => islem.kategori == _filter.selectedCategory).toList();
    }

    // Transaction type filter
    if (_filter.transactionType != null && _filter.transactionType != 'all') {
      filtered = filtered.where((islem) => islem.tip == _filter.transactionType).toList();
    }

    // Sort
    switch (_filter.sortBy) {
      case 'date_oldest':
        filtered.sort((a, b) => a.tarih.compareTo(b.tarih));
        break;
      case 'amount_highest':
        filtered.sort((a, b) => b.tutar.compareTo(a.tutar));
        break;
      case 'amount_lowest':
        filtered.sort((a, b) => a.tutar.compareTo(b.tutar));
        break;
      case 'date_newest':
      default:
        filtered.sort((a, b) => b.tarih.compareTo(a.tarih));
        break;
    }

    return filtered;
  }

  Widget _buildResultsList(BuildContext context, List<Islem> filtered) {
    final theme = Theme.of(context);
    final rateService = ExchangeRateService();
    final totalAmount = filtered.fold(0.0, (sum, islem) => 
      sum + (islem.tip == 'gelir' ? rateService.toDisplayCurrency(islem.tutar, islem.currencyCode) : -rateService.toDisplayCurrency(islem.tutar, islem.currencyCode)));

    if (filtered.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 80,
              color: theme.colorScheme.onSurface.withOpacity(0.3),
            ),
            const SizedBox(height: 20),
            Text(
              'Sonuç bulunamadı',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Farklı arama terimleri deneyin',
              style: TextStyle(
                fontSize: 15,
                color: theme.colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Total Amount Summary
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.grey[200]!,
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Arama Sonucu Toplam',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                CurrencyManager().format(totalAmount),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: totalAmount >= 0 ? FinansAppColors.incomeGreen : FinansAppColors.expenseRed,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${filtered.length} işlem bulundu',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withOpacity(0.5),
                ),
              ),
            ],
          ),
        ),
        // Results List
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final islem = filtered[index];
              final originalIndex = islemler.indexOf(islem);
              
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.grey[200]!,
                    width: 1,
                  ),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: islem.tip == 'gelir' 
                          ? FinansAppColors.incomeGreen.withOpacity(0.1)
                          : FinansAppColors.expenseRed.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      islem.iconData,
                      color: islem.tip == 'gelir' 
                          ? FinansAppColors.incomeGreen
                          : FinansAppColors.expenseRed,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    islem.kategori,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (islem.aciklama != null && islem.aciklama!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            islem.aciklama!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface.withOpacity(0.6),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      const SizedBox(height: 2),
                      Text(
                        DateFormat('d MMMM yyyy, HH:mm', 'tr_TR').format(islem.tarih),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withOpacity(0.5),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${islem.tip == 'gelir' ? '+' : '-'}${CurrencyManager().format(ExchangeRateService().toDisplayCurrency(islem.tutar, islem.currencyCode))}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: islem.tip == 'gelir' 
                              ? FinansAppColors.incomeGreen
                              : FinansAppColors.expenseRed,
                        ),
                      ),
                      if (islem.imagePath != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.attach_file,
                            color: theme.colorScheme.primary,
                            size: 14,
                          ),
                        ),
                    ],
                  ),
                  onTap: () {
                    if (originalIndex != -1) {
                      Navigator.pop(context);
                      onEdit(originalIndex);
                    }
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildRecentSearches(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search,
            size: 80,
            color: theme.colorScheme.onSurface.withOpacity(0.3),
          ),
          const SizedBox(height: 20),
          Text(
            'İşlem Ara',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Başlık, kategori veya tutar ile arayın',
            style: TextStyle(
              fontSize: 15,
              color: theme.colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
        ],
      ),
    );
  }

  void _showFilterBottomSheet(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Container(
          height: MediaQuery.of(context).size.height * 0.8,
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurface.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Filtrele',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _filter = TransactionFilter();
                        });
                        showResults(context);
                        Navigator.pop(context);
                      },
                      child: Text(
                        'Temizle',
                        style: TextStyle(color: theme.colorScheme.primary),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Date Range
                      Text(
                        'Tarih Aralığı',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final date = await showDatePicker(
                                  context: context,
                                  initialDate: _filter.startDate ?? DateTime.now(),
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime.now(),
                                  locale: const Locale('tr', 'TR'),
                                );
                                if (date != null) {
                                  setState(() {
                                    _filter.startDate = date;
                                  });
                                  showResults(context);
                                }
                              },
                              icon: const Icon(Icons.calendar_today, size: 18),
                              label: Text(
                                _filter.startDate != null
                                    ? DateFormat('d MMM yyyy', 'tr_TR').format(_filter.startDate!)
                                    : 'Başlangıç Tarihi',
                                style: TextStyle(
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final date = await showDatePicker(
                                  context: context,
                                  initialDate: _filter.endDate ?? DateTime.now(),
                                  firstDate: _filter.startDate ?? DateTime(2000),
                                  lastDate: DateTime.now(),
                                  locale: const Locale('tr', 'TR'),
                                );
                                if (date != null) {
                                  setState(() {
                                    _filter.endDate = date;
                                  });
                                  showResults(context);
                                }
                              },
                              icon: const Icon(Icons.calendar_today, size: 18),
                              label: Text(
                                _filter.endDate != null
                                    ? DateFormat('d MMM yyyy', 'tr_TR').format(_filter.endDate!)
                                    : 'Bitiş Tarihi',
                                style: TextStyle(
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      // Category Filter
                      Text(
                        'Kategori',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildCategoryChip(context, null, 'Tümü', setState),
                          ...islemler.map((islem) => islem.kategori).toSet().map((category) =>
                            _buildCategoryChip(context, category, category, setState),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      // Transaction Type
                      Text(
                        'İşlem Tipi',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildTypeChip(context, 'all', 'Tümü', setState),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildTypeChip(context, 'gelir', 'Gelir', setState),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildTypeChip(context, 'gider', 'Gider', setState),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      // Sort By
                      Text(
                        'Sırala',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildSortChip(context, 'date_newest', 'Tarih (Yeni)', setState),
                          _buildSortChip(context, 'date_oldest', 'Tarih (Eski)', setState),
                          _buildSortChip(context, 'amount_highest', 'Tutar (Yüksek)', setState),
                          _buildSortChip(context, 'amount_lowest', 'Tutar (Düşük)', setState),
                        ],
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
              // Apply Button
              Padding(
                padding: const EdgeInsets.all(20),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      showResults(context);
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.colorScheme.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Filtreleri Uygula',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChip(BuildContext context, String? category, String label, StateSetter setState) {
    final theme = Theme.of(context);
    final isSelected = _filter.selectedCategory == category;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _filter.selectedCategory = selected ? category : null;
        });
      },
      selectedColor: theme.colorScheme.primary.withOpacity(0.2),
      checkmarkColor: theme.colorScheme.primary,
      labelStyle: TextStyle(
        color: isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurface,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
      ),
    );
  }

  Widget _buildTypeChip(BuildContext context, String type, String label, StateSetter setState) {
    final theme = Theme.of(context);
    final isSelected = _filter.transactionType == type;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _filter.transactionType = type;
        });
      },
      selectedColor: theme.colorScheme.primary.withOpacity(0.2),
      labelStyle: TextStyle(
        color: isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurface,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
      ),
    );
  }

  Widget _buildSortChip(BuildContext context, String sortBy, String label, StateSetter setState) {
    final theme = Theme.of(context);
    final isSelected = _filter.sortBy == sortBy;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _filter.sortBy = sortBy;
        });
      },
      selectedColor: theme.colorScheme.primary.withOpacity(0.2),
      checkmarkColor: theme.colorScheme.primary,
      labelStyle: TextStyle(
        color: isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurface,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
      ),
    );
  }
}