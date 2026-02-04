import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'dart:convert';
import 'main.dart';
import 'services/currency_service.dart';
import 'services/exchange_rate_service.dart';

class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  bool _yukleniyor = true;
  Map<String, CategoryData> _kategoriVerileri = {};
  late Box _budgetsBox;

  // Flat / minimalist chart colors (pastel, yellow-friendly)
  static final List<Color> _chartColors = [
    FinansAppColors.primary,
    const Color(0xFFB3E5FC),
    const Color(0xFFC8E6C9),
    const Color(0xFFFFE0B2),
    const Color(0xFFD1C4E9),
    const Color(0xFFB2DFDB),
    const Color(0xFFF8BBD9),
    const Color(0xFFBBDEFB),
    const Color(0xFFDCEDC8),
    const Color(0xFFFFCCBC),
    FinansAppColors.incomeGreen,
    FinansAppColors.expenseRed,
  ];

  @override
  void initState() {
    super.initState();
    _budgetsBox = Hive.box('budgets');
    _verileriYukle();
  }

  Future<void> _verileriYukle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final veriString = prefs.getString('islemler');
      
      if (veriString != null && veriString.isNotEmpty) {
        final List<dynamic> decodedList = json.decode(veriString);
        final allIslemler = decodedList
            .map((item) => Islem.fromJson(item as Map<String, dynamic>))
            .toList();
        
        // Filter only expenses (gider)
        final giderIslemler = allIslemler.where((i) => i.tip == 'gider').toList();
        
        setState(() {
          _kategoriVerileri = _kategorilereGoreGrupla(giderIslemler);
        });
      }
    } catch (e) {
      debugPrint('Veri yükleme hatası: $e');
    } finally {
      setState(() {
        _yukleniyor = false;
      });
    }
  }

  Map<String, CategoryData> _kategorilereGoreGrupla(List<Islem> islemler) {
    final Map<String, CategoryData> kategoriMap = {};
    final rateService = ExchangeRateService();
    for (var islem in islemler) {
      final amount = rateService.toDisplayCurrency(islem.tutar, islem.currencyCode);
      if (kategoriMap.containsKey(islem.kategori)) {
        kategoriMap[islem.kategori]!.toplam += amount;
      } else {
        kategoriMap[islem.kategori] = CategoryData(
          kategori: islem.kategori,
          toplam: amount,
          iconData: islem.iconData,
        );
      }
    }
    return kategoriMap;
  }

  double _getToplamGider() {
    return _kategoriVerileri.values.fold(0.0, (sum, data) => sum + data.toplam);
  }

  // Bütçe limitini al
  double? _getBudgetLimit(String kategori) {
    return _budgetsBox.get(kategori) as double?;
  }

  // Bütçe limitini kaydet
  Future<void> _setBudgetLimit(String kategori, double limit) async {
    await _budgetsBox.put(kategori, limit);
    setState(() {}); // UI'ı güncelle
  }

  // Bütçe limiti dialog'u
  void _showBudgetDialog(String kategori, double currentSpending) {
    final limitController = TextEditingController(
      text: _getBudgetLimit(kategori)?.toStringAsFixed(2) ?? '',
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          '$kategori Bütçesi',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: FinansAppColors.textDark,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mevcut Harcama: ${CurrencyManager().format(currentSpending)}',
              style: const TextStyle(
                fontSize: 14,
                color: FinansAppColors.textGray,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: limitController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Aylık Limit (${CurrencyManager().symbol})',
                prefixIcon: const Icon(Icons.currency_lira),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Theme.of(context).brightness == Brightness.dark 
                    ? Theme.of(context).colorScheme.surface 
                    : Colors.grey[50],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'İptal',
              style: const TextStyle(color: FinansAppColors.textGray),
            ),
          ),
          TextButton(
            onPressed: () async {
              final limit = double.tryParse(limitController.text.replaceAll(',', '.'));
              if (limit != null && limit > 0) {
                await _setBudgetLimit(kategori, limit);
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('$kategori için bütçe limiti belirlendi: ${CurrencyManager().format(limit)}'),
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: FinansAppColors.primary,
                    ),
                  );
                }
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Lütfen geçerli bir tutar girin'),
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: FinansAppColors.expenseRed,
                  ),
                );
              }
            },
            child: Text(
              'Kaydet',
              style: TextStyle(
                color: FinansAppColors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getProgressColor(double percentage) {
    if (percentage < 50) return FinansAppColors.incomeGreen;
    if (percentage < 80) return FinansAppColors.primary;
    return FinansAppColors.expenseRed;
  }

  List<PieChartSectionData> _buildPieChartSections() {
    if (_kategoriVerileri.isEmpty) return [];
    
    final toplamGider = _getToplamGider();
    if (toplamGider == 0) return [];
    
    final sortedEntries = _kategoriVerileri.entries.toList()
      ..sort((a, b) => b.value.toplam.compareTo(a.value.toplam));
    
    final List<PieChartSectionData> sections = [];
    
    for (int i = 0; i < sortedEntries.length; i++) {
      final entry = sortedEntries[i];
      final yuzde = (entry.value.toplam / toplamGider * 100);
      final color = _chartColors[i % _chartColors.length];
      
      sections.add(
        PieChartSectionData(
          value: entry.value.toplam,
          title: yuzde > 8 ? '${yuzde.toStringAsFixed(0)}%' : '',
          color: color,
          radius: 60,
          titleStyle: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      );
    }
    
    return sections;
  }

  @override
  Widget build(BuildContext context) {
    if (_yukleniyor) {
      return Scaffold(
        backgroundColor: FinansAppColors.background,
        body: Center(
          child: CircularProgressIndicator(
            color: FinansAppColors.primary,
          ),
        ),
      );
    }

    final toplamGider = _getToplamGider();
    final sortedKategoriler = _kategoriVerileri.values.toList()
      ..sort((a, b) => b.toplam.compareTo(a.toplam));

    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: FinansAppColors.background,
      appBar: AppBar(
        title: Text(
          'Analiz',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: FinansAppColors.textDark,
          ),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: FinansAppColors.primary,
        iconTheme: const IconThemeData(color: FinansAppColors.textDark),
      ),
      body: _kategoriVerileri.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.pie_chart_outline,
                    size: 100,
                    color: FinansAppColors.textGray.withOpacity(0.5),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Henüz gider bilgisi yok',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: FinansAppColors.textDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Gider ekleyerek analizleri görebilirsiniz',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: FinansAppColors.textGray,
                    ),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                // Top Section - Pie Chart (flat, no shadow)
                Container(
                  height: MediaQuery.of(context).size.height * 0.35,
                  padding: const EdgeInsets.all(20),
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: FinansAppColors.background,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.grey[200]!,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Gider Dağılımı',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: FinansAppColors.textDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        CurrencyManager().format(toplamGider),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: FinansAppColors.textGray,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: PieChart(
                              PieChartData(
                                sections: _buildPieChartSections(),
                                centerSpaceRadius: 50,
                                sectionsSpace: 2,
                                startDegreeOffset: -90,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Bottom Section - Category List (65% of screen)
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ListView.builder(
                      itemCount: sortedKategoriler.length,
                      itemBuilder: (context, index) {
                        final kategoriData = sortedKategoriler[index];
                        final yuzde = (kategoriData.toplam / toplamGider * 100);
                        final budgetLimit = _getBudgetLimit(kategoriData.kategori);
                        final spending = kategoriData.toplam;
                        final progressPercentage = budgetLimit != null && budgetLimit > 0
                            ? (spending / budgetLimit * 100).clamp(0.0, 100.0)
                            : 0.0;
                        final progressColor = _getProgressColor(progressPercentage);

                        final pastelBg = FinansAppColors.pastelColors[index % FinansAppColors.pastelColors.length];
                        final iconColor = pastelBg.computeLuminance() > 0.5
                            ? FinansAppColors.textDark
                            : Colors.white;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 0),
                          decoration: BoxDecoration(
                            color: FinansAppColors.background,
                            border: Border(
                              bottom: BorderSide(
                                color: Colors.grey[200]!,
                                width: 1,
                              ),
                            ),
                          ),
                          child: Column(
                            children: [
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 14,
                                ),
                                leading: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: pastelBg,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    kategoriData.iconData,
                                    color: iconColor,
                                    size: 22,
                                  ),
                                ),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        kategoriData.kategori,
                                        style: theme.textTheme.bodyLarge?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: FinansAppColors.textDark,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '%${yuzde.toStringAsFixed(1)}',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: FinansAppColors.textGray,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    CurrencyManager().format(kategoriData.toplam),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: FinansAppColors.textGray,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                trailing: IconButton(
                                  icon: Icon(
                                    Icons.track_changes,
                                    color: FinansAppColors.primary,
                                    size: 20,
                                  ),
                                  onPressed: () => _showBudgetDialog(
                                    kategoriData.kategori,
                                    spending,
                                  ),
                                  tooltip: 'Hedef Belirle',
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                ),
                              ),
                              if (budgetLimit != null && budgetLimit > 0)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      LinearProgressIndicator(
                                        value: progressPercentage / 100,
                                        backgroundColor: FinansAppColors.backgroundGray,
                                        valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                                        minHeight: 6,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '${CurrencyManager().format(spending)} / ${CurrencyManager().format(budgetLimit)}',
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: FinansAppColors.textGray,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class CategoryData {
  final String kategori;
  double toplam;
  final IconData iconData;

  CategoryData({
    required this.kategori,
    required this.toplam,
    required this.iconData,
  });
}
