import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'dart:convert';
import 'main.dart';

class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  bool _yukleniyor = true;
  Map<String, CategoryData> _kategoriVerileri = {};
  late Box _budgetsBox;

  // Sophisticated iOS-style chart colors
  final List<Color> _chartColors = [
    const Color(0xFF3B82F6), // Blue
    const Color(0xFF8B5CF6), // Purple
    const Color(0xFF06B6D4), // Cyan
    const Color(0xFF10B981), // Green
    const Color(0xFFF59E0B), // Amber
    const Color(0xFFEF4444), // Red
    const Color(0xFF6366F1), // Indigo
    const Color(0xFFEC4899), // Pink
    const Color(0xFF14B8A6), // Teal
    const Color(0xFFF97316), // Orange
    const Color(0xFF84CC16), // Lime
    const Color(0xFF06B6D4), // Sky
    const Color(0xFFA855F7), // Violet
    const Color(0xFF64748B), // Slate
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
    
    for (var islem in islemler) {
      if (kategoriMap.containsKey(islem.kategori)) {
        kategoriMap[islem.kategori]!.toplam += islem.tutar;
      } else {
        kategoriMap[islem.kategori] = CategoryData(
          kategori: islem.kategori,
          toplam: islem.tutar,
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
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mevcut Harcama: ₺${currentSpending.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: limitController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Aylık Limit (₺)',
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
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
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
                      content: Text('$kategori için bütçe limiti belirlendi: ₺${limit.toStringAsFixed(2)}'),
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: Theme.of(context).colorScheme.primary,
                    ),
                  );
                }
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Lütfen geçerli bir tutar girin'),
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: Colors.orange,
                  ),
                );
              }
            },
            child: Text(
              'Kaydet',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Progress bar rengini belirle
  Color _getProgressColor(double percentage) {
    if (percentage < 50) {
      return const Color(0xFF10B981); // Green
    } else if (percentage < 80) {
      return const Color(0xFFF59E0B); // Orange
    } else {
      return const Color(0xFFEF4444); // Red
    }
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
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final toplamGider = _getToplamGider();
    final sortedKategoriler = _kategoriVerileri.values.toList()
      ..sort((a, b) => b.toplam.compareTo(a.toplam));

    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Analiz',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface,
          ),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: theme.colorScheme.surface,
        iconTheme: IconThemeData(color: theme.colorScheme.onSurface),
      ),
      body: _kategoriVerileri.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.pie_chart_outline,
                    size: 100,
                    color: theme.colorScheme.onSurface.withOpacity(0.3),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Henüz gider bilgisi yok',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Gider ekleyerek analizleri görebilirsiniz',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withOpacity(0.6),
                    ),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                // Top Section - Pie Chart (Max 35% of screen)
                Container(
                  height: MediaQuery.of(context).size.height * 0.35,
                  padding: const EdgeInsets.all(20),
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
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
                          color: theme.colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '₺${toplamGider.toStringAsFixed(2)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface.withOpacity(0.6),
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
                        final color = _chartColors[index % _chartColors.length];
                        
                        final budgetLimit = _getBudgetLimit(kategoriData.kategori);
                        final spending = kategoriData.toplam;
                        final progressPercentage = budgetLimit != null && budgetLimit > 0
                            ? (spending / budgetLimit * 100).clamp(0.0, 100.0)
                            : 0.0;
                        final progressColor = _getProgressColor(progressPercentage);

                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.grey[200]!,
                              width: 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                leading: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: color.withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    kategoriData.iconData,
                                    color: color,
                                    size: 20,
                                  ),
                                ),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        kategoriData.kategori,
                                        style: theme.textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '%${yuzde.toStringAsFixed(1)}',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: color,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    '₺${kategoriData.toplam.toStringAsFixed(2)}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurface.withOpacity(0.6),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                trailing: IconButton(
                                  icon: Icon(
                                    Icons.track_changes,
                                    color: theme.colorScheme.primary,
                                    size: 18,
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
                              // Progress Bar ve Bütçe Bilgisi
                              if (budgetLimit != null && budgetLimit > 0)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      LinearProgressIndicator(
                                        value: progressPercentage / 100,
                                        backgroundColor: theme.brightness == Brightness.dark 
                                            ? theme.colorScheme.surface 
                                            : theme.scaffoldBackgroundColor,
                                        valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                                        minHeight: 6,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '₺${spending.toStringAsFixed(2)} / ₺${budgetLimit.toStringAsFixed(2)}',
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: theme.colorScheme.onSurface.withOpacity(0.5),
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
