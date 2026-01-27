import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../main.dart';
import 'category_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final ThemeManager _themeManager = ThemeManager();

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
