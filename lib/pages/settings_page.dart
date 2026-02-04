import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../main.dart';
import '../services/currency_service.dart';
import '../services/exchange_rate_service.dart';
import '../services/tcmb_service.dart';
import 'category_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final ThemeManager _themeManager = ThemeManager();
  final CurrencyManager _currencyManager = CurrencyManager();

  TCMBRatesResult? _tcmbResult;
  bool _tcmbLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTCMBRates();
  }

  Future<void> _loadTCMBRates() async {
    setState(() => _tcmbLoading = true);
    final result = await fetchTCMBRates();
    if (mounted) {
      if (result.isSuccess) {
        ExchangeRateService().updateRates(
          usdForexSelling: result.usdForexSelling,
          eurForexSelling: result.eurForexSelling,
        );
      }
      setState(() {
        _tcmbResult = result;
        _tcmbLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Ayarlar',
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
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          // T.C. Merkez Bankası Kurları (at top)
          _buildTCMBSection(theme),
          const SizedBox(height: 24),

          // Görünüm (Appearance) Section
          _buildSectionHeader('Görünüm', theme),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.grey[200]!,
                width: 1,
              ),
            ),
            child: SwitchListTile(
              title: Text(
                'Karanlık Mod',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              subtitle: Text(
                'Karanlık tema kullan',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                ),
              ),
              value: _themeManager.isDarkMode,
              onChanged: (value) {
                _themeManager.setTheme(value);
              },
              activeColor: theme.colorScheme.primary,
              secondary: Icon(
                Icons.dark_mode,
                color: theme.colorScheme.primary,
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Para Birimi (Currency) Section
          _buildSectionHeader('Para Birimi', theme),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.grey[200]!,
                width: 1,
              ),
            ),
            child: ListTile(
              leading: Icon(
                Icons.attach_money,
                color: theme.colorScheme.primary,
              ),
              title: Text(
                'Para Birimi',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              subtitle: Text(
                '${_currencyManager.selectedCurrency.symbol} ${_currencyManager.selectedCurrency.name}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                ),
              ),
              trailing: Icon(
                Icons.chevron_right,
                color: theme.colorScheme.onSurface.withOpacity(0.4),
              ),
              onTap: () => _showCurrencyPicker(context),
            ),
          ),

          const SizedBox(height: 24),

          // Veri Yönetimi (Data Management) Section
          _buildSectionHeader('Veri Yönetimi', theme),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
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
                  leading: Icon(
                    Icons.category,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text(
                    'Kategori Yönetimi',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Gelir ve gider kategorilerini düzenle',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withOpacity(0.6),
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: theme.colorScheme.onSurface.withOpacity(0.4),
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const CategoryPage()),
                    );
                    // Categories might have changed, but we don't need to refresh here
                    // as CategoryPage manages its own state
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.red[600],
                  ),
                  title: Text(
                    'Tüm Verileri Sıfırla',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Colors.red[600],
                    ),
                  ),
                  subtitle: Text(
                    'Tüm işlemler, hesaplar ve ayarlar silinecek',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withOpacity(0.6),
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: theme.colorScheme.onSurface.withOpacity(0.4),
                  ),
                  onTap: () => _showResetConfirmationDialog(context),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Hakkında (About) Section
          _buildSectionHeader('Hakkında', theme),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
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
                  leading: Icon(
                    Icons.info_outline,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text(
                    'Uygulama Hakkında',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: theme.colorScheme.onSurface.withOpacity(0.4),
                  ),
                  onTap: () => _showAboutDialog(context),
                ),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: Colors.grey[200],
                  indent: 16,
                  endIndent: 16,
                ),
                ListTile(
                  leading: Icon(
                    Icons.feedback_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text(
                    'İletişim / Geri Bildirim',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: theme.colorScheme.onSurface.withOpacity(0.4),
                  ),
                  onTap: () => _showFeedbackDialog(context),
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildTCMBSection(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    final cardColor = isDark ? theme.colorScheme.surface : Colors.white;
    final borderColor = isDark ? theme.colorScheme.outline.withOpacity(0.3) : Colors.grey[200]!;
    final textColor = theme.colorScheme.onSurface;
    final greyText = theme.colorScheme.onSurface.withOpacity(0.6);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Text(
            'T.C. Merkez Bankası Kurları',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: greyText,
              letterSpacing: 0.5,
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1),
            boxShadow: isDark ? null : [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: _tcmbLoading
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              : _tcmbResult?.isSuccess == true
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.attach_money, color: theme.colorScheme.primary, size: 22),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Dolar: ${_tcmbResult!.usdForexSelling?.toStringAsFixed(2) ?? '—'} ₺',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: textColor,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Icon(Icons.euro, color: theme.colorScheme.primary, size: 22),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Euro: ${_tcmbResult!.eurForexSelling?.toStringAsFixed(2) ?? '—'} ₺',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: textColor,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          if (_tcmbResult?.dateText != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Güncelleme: ${_formatTCMBDate(_tcmbResult!.dateText)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: greyText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      child: Column(
                        children: [
                          Icon(Icons.cloud_off, color: greyText, size: 32),
                          const SizedBox(height: 8),
                          Text(
                            _tcmbResult?.errorMessage ?? 'Bağlantı yok',
                            style: theme.textTheme.bodyMedium?.copyWith(color: greyText),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _tcmbLoading ? null : _loadTCMBRates,
                            icon: const Icon(Icons.refresh, size: 18),
                            label: const Text('Tekrar dene'),
                          ),
                        ],
                      ),
                    ),
        ),
      ],
    );
  }

  String _formatTCMBDate(String? dateText) {
    if (dateText == null || dateText.isEmpty) return '—';
    // TCMB format: "04.02.2025"
    final parts = dateText.split('.');
    if (parts.length != 3) return dateText;
    final day = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final year = int.tryParse(parts[2]);
    if (day == null || month == null || year == null) return dateText;
    final now = DateTime.now();
    if (day == now.day && month == now.month && year == now.year) return 'Bugün';
    return '$day.$month.$year';
  }

  Widget _buildSectionHeader(String title, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onSurface.withOpacity(0.6),
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  void _showCurrencyPicker(BuildContext context) {
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Para Birimi Seçin',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            ...CurrencyManager.supportedCurrencies.map((currency) {
              final isSelected = _currencyManager.selectedCurrency.code == currency.code;
              return ListTile(
                leading: Text(
                  currency.symbol,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
                title: Text(
                  currency.name,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                subtitle: Text(
                  currency.code,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
                trailing: isSelected
                    ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
                    : null,
                onTap: () async {
                  await _currencyManager.setCurrency(currency.code);
                  if (context.mounted) {
                    setState(() {});
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Para birimi: ${currency.name}'),
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: FinansAppColors.primaryIndigo,
                      ),
                    );
                  }
                },
              );
            }),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _showResetConfirmationDialog(BuildContext context) {
    final theme = Theme.of(context);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: Colors.red[600],
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Emin misiniz?',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: theme.colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Tüm işlemler, hesaplar, borçlar ve bütçe ayarları kalıcı olarak silinecek. Bu işlem geri alınamaz.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface.withOpacity(0.7),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'İptal',
              style: TextStyle(
                color: theme.colorScheme.onSurface.withOpacity(0.6),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context); // Close confirmation dialog
              await _resetAllData(context);
            },
            child: Text(
              'Sıfırla',
              style: TextStyle(
                color: Colors.red[600],
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _resetAllData(BuildContext context) async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // 1. Clear SharedPreferences (Transactions) - Use setString with empty array instead of remove
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('islemler', json.encode([])); // Boş array olarak kaydet

                  // 2. Clear Hive Boxes
                  await Hive.box('debts').clear();
                  await Hive.box('budgets').clear();
                  await Hive.box('accounts').clear();
                  await Hive.box('categories').clear();

                  // 3. Re-Initialize Default Accounts and Categories (Critical - prevents crash)
                  // Tüm varsayılan hesapları oluştur
      final defaultCashAccount = Account(
        id: 'default_cash',
        name: 'Nakit',
        type: 'Cash',
        balance: 0.0,
        iconCode: Icons.account_balance_wallet.codePoint,
        colorValue: const Color(0xFF10B981).value, // Green
      );
      
      final defaultCreditAccount = Account(
        id: 'credit_1',
        name: 'Kredi Kartı',
        type: 'CreditCard',
        balance: 0.0,
        iconCode: Icons.credit_card.codePoint,
        colorValue: const Color(0xFFEF4444).value, // Red
      );
      
      final defaultBankAccount = Account(
        id: 'bank_1',
        name: 'Banka Hesabı',
        type: 'Bank',
        balance: 0.0,
        iconCode: Icons.account_balance.codePoint,
        colorValue: FinansAppColors.primaryIndigo.value, // Indigo
      );
      
      // Tüm hesapları kaydet
      await Hive.box('accounts').put(
        defaultCashAccount.id,
        defaultCashAccount.toJson(),
      );
      await Hive.box('accounts').put(
        defaultCreditAccount.id,
        defaultCreditAccount.toJson(),
      );
      await Hive.box('accounts').put(
        defaultBankAccount.id,
        defaultBankAccount.toJson(),
      );

      // 4. Re-Initialize Default Categories (Critical - prevents crash)
      // Tüm varsayılan kategorileri oluştur
      final defaultGelirKategorileri = [
        {'isim': 'Maaş', 'ikon': Icons.attach_money, 'tip': 'gelir'},
        {'isim': 'Ek İş', 'ikon': Icons.work, 'tip': 'gelir'},
        {'isim': 'Yatırım', 'ikon': Icons.trending_up, 'tip': 'gelir'},
        {'isim': 'Hediye', 'ikon': Icons.card_giftcard, 'tip': 'gelir'},
        {'isim': 'Kira Geliri', 'ikon': Icons.home, 'tip': 'gelir'},
        {'isim': 'Diğer', 'ikon': Icons.add_circle, 'tip': 'gelir'},
      ];

      final defaultGiderKategorileri = [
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

      final allDefaultCategories = [
        ...defaultGelirKategorileri,
        ...defaultGiderKategorileri,
      ];

      for (var catData in allDefaultCategories) {
        final category = CategoryItem(
          id: '${catData['tip']}_${catData['isim'].toString().toLowerCase().replaceAll(' ', '_')}',
          name: catData['isim'] as String,
          type: catData['tip'] as String,
          iconCode: (catData['ikon'] as IconData).codePoint,
          colorValue: FinansAppColors.primaryIndigo.value,
        );
        await Hive.box('categories').put(category.id, category.toJson());
      }

      // Close loading dialog
      if (mounted) {
        Navigator.pop(context); // Close loading
      }

      // 4. Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Tüm veriler sıfırlandı'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: FinansAppColors.primaryIndigo,
            duration: const Duration(seconds: 2),
          ),
        );
      }

      // 5. Return true to trigger refresh
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      // Close loading dialog if still open
      if (mounted) {
        Navigator.pop(context); // Close loading
      }

      // Show error message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Hata: ${e.toString()}'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }

      debugPrint('Veri sıfırlama hatası: $e');
    }
  }

  void _showAboutDialog(BuildContext context) {
    final theme = Theme.of(context);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Row(
          children: [
            Icon(
              Icons.account_balance_wallet,
              color: FinansAppColors.primaryIndigo,
              size: 28,
            ),
            const SizedBox(width: 12),
            Text(
              'Cüzdan',
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Versiyon: 1.0.0',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Kişisel finans yönetimi uygulaması. Gelir ve giderlerinizi takip edin, bütçe belirleyin ve finansal hedeflerinize ulaşın.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withOpacity(0.7),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Geliştirici: Cüzdan Ekibi',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withOpacity(0.6),
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Tamam',
              style: TextStyle(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showFeedbackDialog(BuildContext context) {
    final theme = Theme.of(context);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Row(
          children: [
            Icon(
              Icons.feedback_outlined,
              color: theme.colorScheme.primary,
              size: 28,
            ),
            const SizedBox(width: 12),
            Text(
              'Geri Bildirim',
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        content: Text(
          'Geri bildirimleriniz ve önerileriniz bizim için çok değerli. Lütfen uygulama mağazası üzerinden değerlendirme yapın veya destek ekibimizle iletişime geçin.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface.withOpacity(0.7),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Tamam',
              style: TextStyle(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
