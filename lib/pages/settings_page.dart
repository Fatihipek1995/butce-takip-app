import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/currency_service.dart';
import '../services/defaults_service.dart';
import '../services/exchange_rate_service.dart';
import '../services/export_service.dart';
import '../services/security_service.dart';
import '../services/tcmb_service.dart';
import '../theme/app_theme.dart';
import '../widgets/pin_lock_screen.dart';
import 'accounts_page.dart';
import 'category_page.dart';
import 'investments_page.dart';
import 'subscriptions_page.dart';

class SettingsPage extends StatefulWidget {
  final List<Islem> transactions;
  final List<Account> accounts;
  final Future<void> Function(Islem subscription)? onStopRecurring;

  const SettingsPage({
    super.key,
    this.transactions = const [],
    this.accounts = const [],
    this.onStopRecurring,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final ThemeManager _themeManager = ThemeManager();
  final CurrencyManager _currencyManager = CurrencyManager();
  final ExchangeRateService _rateService = ExchangeRateService();
  final SecurityManager _securityManager = SecurityManager();

  TCMBRatesResult? _tcmbResult;
  bool _tcmbLoading = true;
  bool _exporting = false;
  bool _backingUp = false;

  @override
  void initState() {
    super.initState();
    _loadTCMBRates();
  }

  Future<void> _loadTCMBRates() async {
    setState(() => _tcmbLoading = true);
    final result = await fetchTCMBRates();
    if (!mounted) return;
    if (result.isSuccess) {
      _rateService.updateRates(
        usdForexSelling: result.usdForexSelling,
        eurForexSelling: result.eurForexSelling,
        dateText: result.dateText,
      );
    }
    setState(() {
      _tcmbResult = result;
      _tcmbLoading = false;
    });
  }

  Future<void> _exportCsv() async {
    if (widget.transactions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dışa aktarılacak işlem bulunamadı'),
          backgroundColor: FinansAppColors.warningAmber,
        ),
      );
      return;
    }
    setState(() => _exporting = true);
    try {
      final accountNames = {for (final a in widget.accounts) a.id: a.name};
      await ExportService.exportToCSV(
        widget.transactions,
        accountNames: accountNames,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Veriler CSV olarak dışa aktarıldı'),
            backgroundColor: FinansAppColors.incomeGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Hata: $e'),
            backgroundColor: FinansAppColors.expenseRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _shareBackup() async {
    setState(() => _backingUp = true);
    try {
      await BackupService.shareBackupFile();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tam yedek dosyası oluşturuldu (Drive/Dosyalara kaydedebilirsiniz)'),
            backgroundColor: FinansAppColors.incomeGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Yedekleme hatası: $e'),
            backgroundColor: FinansAppColors.expenseRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _backingUp = false);
    }
  }

  Future<void> _copyBackup() async {
    await BackupService.copyBackupToClipboard();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Tam yedek JSON olarak panoya kopyalandı'),
        backgroundColor: FinansAppColors.primary,
      ),
    );
  }

  Future<void> _showRestoreDialog() async {
    final restored = await showDialog<bool>(
      context: context,
      builder: (_) => const _RestoreBackupDialog(),
    );
    if (restored == true && mounted) {
      await _currencyManager.init();
      await _securityManager.init();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Yedek başarıyla geri yüklendi'),
          backgroundColor: FinansAppColors.incomeGreen,
        ),
      );
      Navigator.pop(context, true);
    }
  }

  Future<void> _handlePinToggle(bool enable) async {
    if (!enable) {
      await _securityManager.disablePin();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PIN kilidi kapatıldı')),
        );
      }
      return;
    }

    final createdPin = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (ctx) => PinLockScreen(
          mode: PinScreenMode.setup,
          onPinCreated: (pin) => Navigator.pop(ctx, pin),
        ),
      ),
    );
    if (createdPin != null && mounted) {
      await _securityManager.setPin(createdPin);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('4 haneli PIN kilidi etkinleştirildi'),
          backgroundColor: FinansAppColors.incomeGreen,
        ),
      );
    }
  }

  void _showBudgetStartDayPicker() {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bütçe Başlangıç Günü (Maaş Günü)',
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Aylık dönemlerin ayın kaçında başlayacağını seçin.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 220,
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: 28,
                  itemBuilder: (_, index) {
                    final day = index + 1;
                    final selected = _securityManager.budgetStartDay == day;
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () async {
                        await _securityManager.setBudgetStartDay(day);
                        if (!sheetCtx.mounted) return;
                        Navigator.pop(sheetCtx);
                        if (mounted) setState(() {});
                      },
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$day',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          _buildTCMBSection(theme),
          const SizedBox(height: 20),

          _buildSectionHeader('Güvenlik & Gizlilik', theme),
          _sectionCard(
            theme: theme,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(Icons.visibility_off_outlined, color: theme.colorScheme.primary),
                  title: Text(
                    'Gizlilik Modu',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Tüm tutarları •••• şeklinde gizle',
                    style: theme.textTheme.bodySmall,
                  ),
                  value: _securityManager.isPrivacyMode,
                  onChanged: (v) async {
                    await _securityManager.setPrivacyMode(v);
                    if (mounted) setState(() {});
                  },
                  activeThumbColor: theme.colorScheme.primary,
                ),
                Divider(height: 1, color: theme.dividerColor, indent: 16, endIndent: 16),
                SwitchListTile(
                  secondary: Icon(Icons.lock_outline_rounded, color: theme.colorScheme.primary),
                  title: Text(
                    'Uygulama PIN Kilidi',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    _securityManager.isPinEnabled
                        ? 'Açılışta 4 haneli PIN soruluyor'
                        : 'Açılışta 4 haneli şifre koruması ekle',
                    style: theme.textTheme.bodySmall,
                  ),
                  value: _securityManager.isPinEnabled,
                  onChanged: _handlePinToggle,
                  activeThumbColor: theme.colorScheme.primary,
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          _buildSectionHeader('Görünüm & Bütçe Döngüsü', theme),
          _sectionCard(
            theme: theme,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(Icons.dark_mode_rounded, color: theme.colorScheme.primary),
                  title: Text(
                    'Karanlık Mod',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('Göz yormayan koyu arayüz', style: theme.textTheme.bodySmall),
                  value: _themeManager.isDarkMode,
                  onChanged: (value) async {
                    await _themeManager.setTheme(value);
                    if (mounted) setState(() {});
                  },
                  activeThumbColor: theme.colorScheme.primary,
                ),
                Divider(height: 1, color: theme.dividerColor, indent: 16, endIndent: 16),
                ListTile(
                  leading: Icon(Icons.currency_exchange_rounded, color: theme.colorScheme.primary),
                  title: Text(
                    'Görüntüleme Para Birimi',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${_currencyManager.selectedCurrency.symbol} ${_currencyManager.selectedCurrency.name}',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showCurrencyPicker(context),
                ),
                Divider(height: 1, color: theme.dividerColor, indent: 16, endIndent: 16),
                ListTile(
                  leading: Icon(Icons.event_repeat_rounded, color: theme.colorScheme.primary),
                  title: Text(
                    'Maaş Günü / Bütçe Başlangıcı',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    _securityManager.budgetStartDay == 1
                        ? 'Her ayın 1. günü (Takvim ayı)'
                        : 'Her ayın ${_securityManager.budgetStartDay}. günü başlar',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _showBudgetStartDayPicker,
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          _buildSectionHeader('Yönetim & Araçlar', theme),
          _sectionCard(
            theme: theme,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.account_balance_rounded, color: theme.colorScheme.primary),
                  title: Text(
                    'Hesap Yönetimi',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Nakit, banka, kredi kartı kesim & son ödeme günleri',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AccountsPage()),
                  ),
                ),
                Divider(height: 1, color: theme.dividerColor, indent: 16, endIndent: 16),
                ListTile(
                  leading: Icon(Icons.category_rounded, color: theme.colorScheme.primary),
                  title: Text(
                    'Kategori Yönetimi',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Gelir ve gider kategorilerini özelleştir',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CategoryPage()),
                  ),
                ),
                Divider(height: 1, color: theme.dividerColor, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.diamond_outlined, color: FinansAppColors.warningAmber),
                  title: Text(
                    'Altın & Yatırım Portföyü',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Gram/çeyrek altın ve döviz varlıklarını takip et',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const InvestmentsPage()),
                  ),
                ),
                Divider(height: 1, color: theme.dividerColor, indent: 16, endIndent: 16),
                ListTile(
                  leading: Icon(Icons.subscriptions_outlined, color: theme.colorScheme.primary),
                  title: Text(
                    'Abonelik & Taksit Merkezi',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Düzenli sabit giderler ve kalan taksit planları',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    final accNames = {for (final a in widget.accounts) a.id: a.name};
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SubscriptionsPage(
                          transactions: widget.transactions,
                          accountNames: accNames,
                          onStopRecurring: widget.onStopRecurring ?? (_) async {},
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          _buildSectionHeader('Yedekleme & Veri Yönetimi', theme),
          _sectionCard(
            theme: theme,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.cloud_upload_outlined, color: theme.colorScheme.primary),
                  title: Text(
                    'Tam Yedek Al (JSON Paylaş)',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Drive, Dosyalar veya e-postaya tam yedek kaydet',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: _backingUp
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: _backingUp ? null : _shareBackup,
                ),
                Divider(height: 1, color: theme.dividerColor, indent: 16, endIndent: 16),
                ListTile(
                  leading: Icon(Icons.copy_rounded, color: theme.colorScheme.primary),
                  title: Text(
                    'Yedeği Panoya Kopyala',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('JSON verisini hızlıca kopyala', style: theme.textTheme.bodySmall),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _copyBackup,
                ),
                Divider(height: 1, color: theme.dividerColor, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.restore_rounded, color: FinansAppColors.incomeGreen),
                  title: Text(
                    'Yedekten Geri Yükle',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Kopyaladığınız JSON yedeğinden tüm verileri kurtarın',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _showRestoreDialog,
                ),
                Divider(height: 1, color: theme.dividerColor, indent: 16, endIndent: 16),
                ListTile(
                  leading: Icon(Icons.ios_share_rounded, color: theme.colorScheme.primary),
                  title: Text(
                    'Verileri CSV Olarak Dışa Aktar',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Excel uyumlu Türkçe işlem geçmişi (${widget.transactions.length} işlem)',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: _exporting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: _exporting ? null : _exportCsv,
                ),
                Divider(height: 1, color: theme.dividerColor, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(
                    Icons.warning_amber_rounded,
                    color: FinansAppColors.expenseRed,
                  ),
                  title: Text(
                    'Tüm Verileri Sıfırla',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: FinansAppColors.expenseRed,
                    ),
                  ),
                  subtitle: Text(
                    'Tüm işlemler, hesaplar, yatırımlar, borçlar ve hedefler silinir',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _showResetConfirmationDialog,
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          _buildSectionHeader('Hakkında', theme),
          _sectionCard(
            theme: theme,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.info_outline_rounded, color: theme.colorScheme.primary),
                  title: Text(
                    'Uygulama Hakkında',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('Cüzdan · v1.1.0', style: theme.textTheme.bodySmall),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showAboutDialog(context),
                ),
                Divider(height: 1, color: theme.dividerColor, indent: 16, endIndent: 16),
                ListTile(
                  leading: Icon(Icons.feedback_outlined, color: theme.colorScheme.primary),
                  title: Text(
                    'Geri Bildirim',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showFeedbackDialog(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _sectionCard({required ThemeData theme, required Widget child}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _buildTCMBSection(ThemeData theme) {
    final usd = _tcmbResult?.usdForexSelling ?? _rateService.usdToTry;
    final eur = _tcmbResult?.eurForexSelling ?? _rateService.eurToTry;
    final dateText = _tcmbResult?.dateText ?? _rateService.dateText;
    final hasAnyRate = usd != null || eur != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 4, 16, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'T.C. Merkez Bankası Kurları',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
              IconButton(
                onPressed: _tcmbLoading ? null : _loadTCMBRates,
                icon: const Icon(Icons.refresh_rounded, size: 20),
                tooltip: 'Kurları Yenile',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
        _sectionCard(
          theme: theme,
          child: _tcmbLoading && !hasAnyRate
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              : hasAnyRate
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _rateBadge(
                                  theme: theme,
                                  symbol: '\$',
                                  label: 'USD / TRY',
                                  rate: usd != null ? '${usd.toStringAsFixed(2)} ₺' : '—',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _rateBadge(
                                  theme: theme,
                                  symbol: '€',
                                  label: 'EUR / TRY',
                                  rate: eur != null ? '${eur.toStringAsFixed(2)} ₺' : '—',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Tarih: ${_formatTCMBDate(dateText)}',
                                style: theme.textTheme.bodySmall,
                              ),
                              if (_rateService.isFromCache && _tcmbResult?.isSuccess != true)
                                Text(
                                  'Önbellekten gösteriliyor',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: FinansAppColors.warningAmber,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Icon(
                            Icons.cloud_off_rounded,
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
                            size: 32,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _tcmbResult?.errorMessage ?? 'Kur bilgisi alınamadı',
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 6),
                          TextButton.icon(
                            onPressed: _tcmbLoading ? null : _loadTCMBRates,
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Tekrar Dene'),
                          ),
                        ],
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _rateBadge({
    required ThemeData theme,
    required String symbol,
    required String label,
    required String rate,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            alignment: Alignment.center,
            child: Text(
              symbol,
              style: TextStyle(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelSmall),
                Text(
                  rate,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: kTabularFigures,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatTCMBDate(String? dateText) {
    if (dateText == null || dateText.isEmpty) return '—';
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
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Para Birimi Seçin',
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            ...CurrencyManager.supportedCurrencies.map((currency) {
              final isSelected = _currencyManager.selectedCurrency.code == currency.code;
              return ListTile(
                leading: Text(
                  currency.symbol,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.primary,
                  ),
                ),
                title: Text(currency.name),
                subtitle: Text(currency.code),
                trailing: isSelected
                    ? Icon(Icons.check_circle_rounded, color: theme.colorScheme.primary)
                    : null,
                onTap: () async {
                  await _currencyManager.setCurrency(currency.code);
                  if (!sheetCtx.mounted) return;
                  Navigator.pop(sheetCtx);
                  if (!mounted) return;
                  setState(() {});
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(
                      content: Text('Para birimi: ${currency.name}'),
                      backgroundColor: FinansAppColors.primary,
                    ),
                  );
                },
              );
            }),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _showResetConfirmationDialog() {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: FinansAppColors.expenseRed, size: 26),
            SizedBox(width: 10),
            Expanded(child: Text('Tüm Verileri Sıfırla')),
          ],
        ),
        content: const Text(
          'Tüm işlemler, hesaplar, yatırımlar, borçlar, birikim hedefleri ve bütçe limitleri kalıcı olarak silinecek. Bu işlem geri alınamaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
              _resetAllData();
            },
            child: const Text(
              'Sıfırla',
              style: TextStyle(color: FinansAppColors.expenseRed, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _resetAllData() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('islemler', json.encode([]));

      await Hive.box('debts').clear();
      await Hive.box('budgets').clear();
      await Hive.box('accounts').clear();
      await Hive.box('categories').clear();
      await Hive.box('savings').clear();
      if (Hive.isBoxOpen('investments')) {
        await Hive.box('investments').clear();
      }

      await DefaultsService.ensureDefaultAccounts(Hive.box('accounts'));
      await DefaultsService.ensureDefaultCategories(Hive.box('categories'));

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tüm veriler sıfırlandı'),
          backgroundColor: FinansAppColors.primary,
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Veri sıfırlama hatası: $e');
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Hata: $e'),
          backgroundColor: FinansAppColors.expenseRed,
        ),
      );
    }
  }

  void _showAboutDialog(BuildContext context) {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.account_balance_wallet_rounded, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            const Text('Cüzdan'),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Versiyon: 1.1.0 (+4)', style: TextStyle(fontWeight: FontWeight.w600)),
            SizedBox(height: 12),
            Text(
              'Kişisel finans yönetimi uygulaması. Gelir, gider, taksit, bütçe, borç/alacak, birikim hedefi ve yatırım portföyünüzü tek yerden güvenle yönetin.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Tamam'),
          ),
        ],
      ),
    );
  }

  void _showFeedbackDialog(BuildContext context) {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.feedback_outlined, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            const Text('Geri Bildirim'),
          ],
        ),
        content: const Text(
          'Görüş ve önerileriniz Cüzdan\'ı geliştirmemize yardımcı oluyor. Google Play Store üzerinden değerlendirme bırakabilir veya destek kanallarımızdan bize ulaşabilirsiniz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Tamam'),
          ),
        ],
      ),
    );
  }
}

class _RestoreBackupDialog extends StatefulWidget {
  const _RestoreBackupDialog();

  @override
  State<_RestoreBackupDialog> createState() => _RestoreBackupDialogState();
}

class _RestoreBackupDialogState extends State<_RestoreBackupDialog> {
  final _controller = TextEditingController();
  bool _restoring = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData('text/plain');
    if (data?.text != null && mounted) {
      setState(() {
        _controller.text = data!.text!;
        _error = null;
      });
    }
  }

  Future<void> _restore() async {
    if (_controller.text.trim().isEmpty) {
      setState(() => _error = 'Lütfen yedek JSON metnini yapıştırın');
      return;
    }
    setState(() {
      _restoring = true;
      _error = null;
    });
    try {
      await BackupService.restoreFromJsonString(_controller.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('FormatException: ', '');
          _restoring = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Yedekten Geri Yükle'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Önceden aldığınız Cüzdan JSON yedeğini aşağıya yapıştırın. Mevcut veriler yedekteki verilerle değiştirilecektir.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _pasteFromClipboard,
              icon: const Icon(Icons.paste_rounded, size: 18),
              label: const Text('Panodan Yapıştır'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _controller,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: '{"app": "cuzdan", ...}',
                isDense: true,
              ),
              style: const TextStyle(fontSize: 12),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(
                  color: FinansAppColors.expenseRed,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _restoring ? null : () => Navigator.pop(context, false),
          child: const Text('İptal'),
        ),
        ElevatedButton(
          onPressed: _restoring ? null : _restore,
          style: ElevatedButton.styleFrom(
            backgroundColor: theme.colorScheme.primary,
            foregroundColor: theme.colorScheme.onPrimary,
          ),
          child: _restoring
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Geri Yükle'),
        ),
      ],
    );
  }
}
