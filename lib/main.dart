import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'debt_page.dart';
import 'models/models.dart';
import 'pages/investments_page.dart';
import 'pages/savings_page.dart';
import 'pages/settings_page.dart';
import 'pages/subscriptions_page.dart';
import 'services/currency_service.dart';
import 'services/defaults_service.dart';
import 'services/exchange_rate_service.dart';
import 'services/finance_calculator.dart';
import 'services/receipt_storage_service.dart';
import 'services/security_service.dart';
import 'services/tcmb_service.dart';
import 'statistics_page.dart';
import 'theme/app_theme.dart';
import 'widgets/add_debt_sheet.dart';
import 'widgets/add_transaction_sheet.dart';
import 'widgets/alerts_sheet.dart';
import 'widgets/edit_transaction_sheet.dart';
import 'widgets/pin_lock_screen.dart';
import 'widgets/receipt_image.dart';
import 'widgets/transaction_search_delegate.dart';

export 'models/models.dart';
export 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Google Play Fotoğraf ve Video İzinleri Politikası uyumu: Android sistem Fotoğraf Seçici'yi kullan
  final imagePickerImplementation = ImagePickerPlatform.instance;
  if (imagePickerImplementation is ImagePickerAndroid) {
    imagePickerImplementation.useAndroidPhotoPicker = true;
  }

  await Hive.initFlutter();
  await Hive.openBox('budgets');
  await Hive.openBox('debts');
  await Hive.openBox('settings');
  await Hive.openBox('accounts');
  await Hive.openBox('categories');
  await Hive.openBox('savings');
  await Hive.openBox('investments');

  await initializeDateFormatting('tr_TR', null);

  await ThemeManager().init();
  await CurrencyManager().init();
  await SecurityManager().init();
  ExchangeRateService().initFromCache();

  runApp(const FinansApp());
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
  final _securityManager = SecurityManager();
  late bool _isLocked;

  @override
  void initState() {
    super.initState();
    _isLocked = _securityManager.isPinEnabled;
    _fetchRatesInBackground();
  }

  Future<void> _fetchRatesInBackground() async {
    final result = await fetchTCMBRates();
    if (result.isSuccess) {
      _exchangeRateService.updateRates(
        usdForexSelling: result.usdForexSelling,
        eurForexSelling: result.eurForexSelling,
        dateText: result.dateText,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _themeManager,
        _currencyManager,
        _exchangeRateService,
        _securityManager,
      ]),
      builder: (context, _) {
        return MaterialApp(
          title: 'Cüzdan',
          debugShowCheckedModeBanner: false,
          theme: AppThemes.lightTheme,
          darkTheme: AppThemes.darkTheme,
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
          home: (_isLocked && _securityManager.isPinEnabled)
              ? PinLockScreen(
                  mode: PinScreenMode.unlock,
                  onUnlocked: () => setState(() => _isLocked = false),
                )
              : const AnaSayfa(),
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
  List<CategoryItem> categories = [];

  bool _yukleniyor = true;
  int _selectedIndex = 0;
  late DateTime _selectedMonth;
  String? _selectedAccountFilterId;
  int _debtEpoch = 0;

  late Box _accountsBox;
  late Box _categoriesBox;
  late Box _investmentsBox;
  final ExchangeRateService _exchangeRateService = ExchangeRateService();
  final SecurityManager _securityManager = SecurityManager();

  @override
  void initState() {
    super.initState();
    _accountsBox = Hive.box('accounts');
    _categoriesBox = Hive.box('categories');
    _investmentsBox = Hive.box('investments');
    _selectedMonth = FinanceCalculator.currentCycleAnchor(
      _securityManager.budgetStartDay,
    );
    _exchangeRateService.addListener(_onExchangeRatesChanged);
    _bootstrapData();
  }

  @override
  void dispose() {
    _exchangeRateService.removeListener(_onExchangeRatesChanged);
    super.dispose();
  }

  void _onExchangeRatesChanged() {
    if (!mounted || _yukleniyor || accounts.isEmpty) return;
    _updateAccountBalances();
  }

  Future<void> _bootstrapData() async {
    await DefaultsService.ensureDefaultAccounts(_accountsBox);
    await DefaultsService.ensureDefaultCategories(_categoriesBox);
    _loadAccounts(notify: false);
    _loadCategories(notify: false);
    await _verileriYukle();
    if (!mounted) return;
    _checkRecurringTransactions();
    _updateAccountBalances();
  }

  int get _budgetStartDay => _securityManager.budgetStartDay;

  List<Map<String, dynamic>> get gelirKategorileri => categories
      .where((c) => c.type == 'gelir')
      .map((c) => {'isim': c.name, 'ikon': c.iconData, 'tip': c.type})
      .toList();

  List<Map<String, dynamic>> get giderKategorileri => categories
      .where((c) => c.type == 'gider')
      .map((c) => {'isim': c.name, 'ikon': c.iconData, 'tip': c.type})
      .toList();

  Map<String, String> get _accountNameMap => {
        for (final a in accounts) a.id: a.name,
      };

  List<Islem> get _aylikIslemler => islemler.where((i) {
        final inCycle = FinanceCalculator.isInBudgetCycle(
          i.tarih,
          _selectedMonth,
          _budgetStartDay,
        );
        if (!inCycle) return false;
        if (_selectedAccountFilterId != null) {
          return i.accountId == _selectedAccountFilterId;
        }
        return true;
      }).toList();

  double _getAylikToplamGelir() {
    final rateService = ExchangeRateService();
    return _aylikIslemler
        .where((i) => i.tip == 'gelir' && !i.isTransfer)
        .fold(
          0.0,
          (sum, i) => sum + rateService.toDisplayCurrency(i.tutar, i.currencyCode),
        );
  }

  double _getAylikToplamGider() {
    final rateService = ExchangeRateService();
    return _aylikIslemler
        .where((i) => i.tip == 'gider' && !i.isTransfer)
        .fold(
          0.0,
          (sum, i) => sum + rateService.toDisplayCurrency(i.tutar, i.currencyCode),
        );
  }

  double _getInvestmentsTotalTry() {
    final rates = ExchangeRateService();
    return _investmentsBox.values
        .map((v) {
          try {
            return v is Map ? InvestmentAsset.fromJson(v) : null;
          } catch (_) {
            return null;
          }
        })
        .whereType<InvestmentAsset>()
        .fold(
          0.0,
          (s, a) => s + a.valueTry(liveUsdTry: rates.usdToTry, liveEurTry: rates.eurToTry),
        );
  }

  List<AppAlert> _computeAlerts() {
    final debts = Hive.box('debts')
        .values
        .map((v) {
          try {
            return v is Map ? DebtItem.fromJson(v) : null;
          } catch (_) {
            return null;
          }
        })
        .whereType<DebtItem>()
        .toList();

    final goals = Hive.box('savings')
        .values
        .map((v) {
          try {
            return v is Map ? SavingsGoal.fromJson(v) : null;
          } catch (_) {
            return null;
          }
        })
        .whereType<SavingsGoal>()
        .toList();

    final budgetsBox = Hive.box('budgets');
    final budgetLimitsTry = <String, double>{};
    for (final k in budgetsBox.keys) {
      final val = budgetsBox.get(k);
      if (val is num && val > 0) {
        budgetLimitsTry[k.toString()] = val.toDouble();
      }
    }

    return FinanceCalculator.generateAlerts(
      transactions: islemler,
      accounts: accounts,
      debts: debts,
      goals: goals,
      budgetLimitsTry: budgetLimitsTry,
      budgetStartDay: _budgetStartDay,
    );
  }

  bool get _isCurrentCycle {
    final current = FinanceCalculator.currentCycleAnchor(_budgetStartDay);
    return _selectedMonth.year == current.year && _selectedMonth.month == current.month;
  }

  Future<void> _verileriYukle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final veriString = prefs.getString('islemler');
      final List<Islem> loaded = [];
      if (veriString != null && veriString.isNotEmpty) {
        final decodedList = json.decode(veriString) as List<dynamic>;
        for (final item in decodedList) {
          try {
            if (item is Map) {
              loaded.add(Islem.fromJson(item));
            }
          } catch (e) {
            debugPrint('İşlem parse hatası: $e');
          }
        }
      }
      if (mounted) {
        setState(() {
          islemler = loaded;
          _yukleniyor = false;
        });
      }
    } catch (e) {
      debugPrint('Veri yükleme hatası: $e');
      if (mounted) {
        setState(() {
          islemler = [];
          _yukleniyor = false;
        });
      }
    }
  }

  Future<void> _verileriKaydet() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = islemler.map((islem) => islem.toJson()).toList();
      await prefs.setString('islemler', json.encode(jsonList));
    } catch (e) {
      debugPrint('Veri kaydetme hatası: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Veri kaydedilirken bir hata oluştu'),
            backgroundColor: FinansAppColors.warningAmber,
          ),
        );
      }
    }
  }

  void _loadAccounts({bool notify = true}) {
    try {
      final loaded = _accountsBox.values
          .map((item) {
            try {
              return item is Map ? Account.fromJson(item) : null;
            } catch (_) {
              return null;
            }
          })
          .whereType<Account>()
          .toList();

      if (notify && mounted) {
        setState(() {
          accounts = loaded;
          if (_selectedAccountFilterId != null &&
              !accounts.any((a) => a.id == _selectedAccountFilterId)) {
            _selectedAccountFilterId = null;
          }
        });
      } else {
        accounts = loaded;
      }
    } catch (e) {
      debugPrint('Hesap yükleme hatası: $e');
    }
  }

  void _loadCategories({bool notify = true}) {
    try {
      final loaded = _categoriesBox.values
          .map((item) {
            try {
              return item is Map ? CategoryItem.fromJson(item) : null;
            } catch (_) {
              return null;
            }
          })
          .whereType<CategoryItem>()
          .toList();

      if (notify && mounted) {
        setState(() => categories = loaded);
      } else {
        categories = loaded;
      }
    } catch (e) {
      debugPrint('Kategori yükleme hatası: $e');
    }
  }

  void _updateAccountBalances() {
    final updated = FinanceCalculator.calculateAccountBalances(
      accounts,
      islemler,
      rateService: _exchangeRateService,
    );

    if (mounted) {
      setState(() => accounts = updated);
    } else {
      accounts = updated;
    }

    for (final account in updated) {
      _accountsBox.put(account.id, account.toJson());
    }
  }

  void _checkRecurringTransactions() {
    final generated = FinanceCalculator.generateMissingRecurringTransactions(islemler);
    if (generated.isEmpty) return;

    setState(() {
      for (final item in generated.reversed) {
        islemler.insert(0, item);
      }
    });
    _verileriKaydet();
    _updateAccountBalances();

    if (mounted) {
      final names = generated.map((e) => e.kategori).toSet().join(', ');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tekrarlayan işlemler eklendi: $names'),
          backgroundColor: FinansAppColors.primary,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> _stopRecurring(Islem sub) async {
    final idx = islemler.indexWhere((e) => e.id == sub.id);
    if (idx == -1) return;
    setState(() {
      islemler[idx] = islemler[idx].copyWith(isRecurring: false);
    });
    await _verileriKaydet();
  }

  Map<DateTime, List<Islem>> _gruplanmisIslemler() {
    final Map<DateTime, List<Islem>> grouped = {};
    final sorted = List<Islem>.from(_aylikIslemler)
      ..sort((a, b) => b.tarih.compareTo(a.tarih));

    for (final islem in sorted) {
      final key = DateTime(islem.tarih.year, islem.tarih.month, islem.tarih.day);
      grouped.putIfAbsent(key, () => []).add(islem);
    }
    return grouped;
  }

  String _formatGunBasligi(DateTime tarih) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final dateOnly = DateTime(tarih.year, tarih.month, tarih.day);

    if (dateOnly == today) return 'Bugün';
    if (dateOnly == yesterday) return 'Dün';

    final formatted = DateFormat('d MMMM EEEE', 'tr_TR').format(tarih);
    final parts = formatted.split(' ');
    if (parts.length >= 3 && parts[2].isNotEmpty) {
      parts[2] = parts[2][0].toUpperCase() + parts[2].substring(1).toLowerCase();
      return parts.join(' ');
    }
    return formatted;
  }

  Future<void> _deleteTransactionWithUndo(Islem target) async {
    final List<({int index, Islem item})> removed = [];

    if (target.transferId != null) {
      for (var i = islemler.length - 1; i >= 0; i--) {
        if (islemler[i].transferId == target.transferId) {
          removed.add((index: i, item: islemler[i]));
        }
      }
    } else {
      final idx = islemler.indexOf(target);
      if (idx != -1) {
        removed.add((index: idx, item: target));
      }
    }

    if (removed.isEmpty) return;

    setState(() {
      for (final r in removed) {
        islemler.removeAt(r.index);
      }
    });
    await _verileriKaydet();
    _updateAccountBalances();

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          removed.length > 1
              ? 'Transferin her iki hesaptaki kaydı silindi'
              : 'İşlem silindi',
        ),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Geri Al',
          onPressed: () {
            if (!mounted) return;
            setState(() {
              final ascending = List.of(removed)
                ..sort((a, b) => a.index.compareTo(b.index));
              for (final r in ascending) {
                final insertAt = r.index.clamp(0, islemler.length);
                islemler.insert(insertAt, r.item);
              }
            });
            _verileriKaydet();
            _updateAccountBalances();
          },
        ),
      ),
    );
  }

  void _showSearch(BuildContext context) {
    showSearch<Islem?>(
      context: context,
      delegate: TransactionSearchDelegate(
        islemler: islemler,
        accountNames: _accountNameMap,
        onEdit: (selectedIslem) {
          final index = islemler.indexWhere((e) => e.id == selectedIslem.id);
          if (index == -1) return;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _islemDuzenleDialog(this.context, index);
            }
          });
        },
      ),
    );
  }

  void _showAlertsSheet() {
    final alerts = _computeAlerts();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AlertsBottomSheet(alerts: alerts),
    );
  }

  Future<void> _openSettings() async {
    final bool? shouldRefresh = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          transactions: islemler,
          accounts: accounts,
          onStopRecurring: _stopRecurring,
        ),
      ),
    );
    if (!mounted) return;
    if (shouldRefresh == true) {
      await _verileriYukle();
      _loadAccounts();
      _loadCategories();
      _selectedMonth = FinanceCalculator.currentCycleAnchor(_budgetStartDay);
      _updateAccountBalances();
      setState(() => _debtEpoch++);
    } else {
      _loadAccounts();
      _loadCategories();
      _updateAccountBalances();
      setState(() {});
    }
  }

  Future<void> _openInvestments() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const InvestmentsPage()),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openSubscriptions() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SubscriptionsPage(
          transactions: islemler,
          accountNames: _accountNameMap,
          onStopRecurring: _stopRecurring,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  void _handleSavingsContribution({
    required double amount,
    required String accountId,
    required String goalName,
    required String currencyCode,
  }) {
    final islem = Islem(
      id: 'sav_${DateTime.now().microsecondsSinceEpoch}',
      kategori: 'Birikim',
      tutar: amount,
      tip: 'gider',
      tarih: DateTime.now(),
      aciklama: 'Birikim: $goalName',
      iconCode: Icons.savings.codePoint,
      accountId: accountId,
      currencyCode: currencyCode,
    );
    setState(() => islemler.insert(0, islem));
    _verileriKaydet();
    _updateAccountBalances();
  }

  void _handleDebtPaid({
    required DebtItem debt,
    required String accountId,
    required bool createTransaction,
  }) {
    if (!createTransaction) return;
    final isAlacak = debt.type == 'Lent';
    final islem = Islem(
      id: 'debt_${DateTime.now().microsecondsSinceEpoch}',
      kategori: isAlacak ? 'Alacak Tahsilatı' : 'Borç Ödemesi',
      tutar: debt.amount,
      tip: isAlacak ? 'gelir' : 'gider',
      tarih: DateTime.now(),
      aciklama: debt.personName,
      iconCode: isAlacak ? Icons.trending_up.codePoint : Icons.trending_down.codePoint,
      accountId: accountId,
      currencyCode: debt.currencyCode,
    );
    setState(() => islemler.insert(0, islem));
    _verileriKaydet();
    _updateAccountBalances();
  }

  @override
  Widget build(BuildContext context) {
    if (_yukleniyor) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final theme = Theme.of(context);
    const titles = ['Cüzdan', 'Analiz', 'Borç Defteri', 'Birikim Hedefleri'];
    final alertsCount = _computeAlerts().length;
    final privacyOn = _securityManager.isPrivacyMode;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(titles[_selectedIndex]),
        actions: [
          IconButton(
            icon: Icon(
              privacyOn ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            ),
            onPressed: () => _securityManager.togglePrivacyMode(),
            tooltip: privacyOn ? 'Tutarları Göster' : 'Gizlilik Modu',
          ),
          IconButton(
            onPressed: _showAlertsSheet,
            tooltip: 'Hatırlatıcılar',
            icon: Badge(
              isLabelVisible: alertsCount > 0,
              label: Text('$alertsCount'),
              child: const Icon(Icons.notifications_none_rounded),
            ),
          ),
          if (_selectedIndex == 0)
            IconButton(
              icon: const Icon(Icons.search_rounded),
              onPressed: () => _showSearch(context),
              tooltip: 'Ara ve Filtrele',
            ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
            tooltip: 'Ayarlar',
          ),
        ],
      ),
      drawer: _buildDrawer(context),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          _buildHomePage(),
          StatisticsPage(
            transactions: islemler,
            accounts: accounts,
          ),
          DebtPage(
            key: ValueKey(_debtEpoch),
            accounts: accounts,
            onDebtPaid: _handleDebtPaid,
          ),
          SavingsPage(
            accounts: accounts,
            onContribution: _handleSavingsContribution,
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: theme.dividerColor, width: 1)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) => setState(() => _selectedIndex = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long_rounded),
              label: 'İşlemler',
            ),
            NavigationDestination(
              icon: Icon(Icons.pie_chart_outline_rounded),
              selectedIcon: Icon(Icons.pie_chart_rounded),
              label: 'Analiz',
            ),
            NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: Icon(Icons.account_balance_wallet_rounded),
              label: 'Borçlar',
            ),
            NavigationDestination(
              icon: Icon(Icons.savings_outlined),
              selectedIcon: Icon(Icons.savings_rounded),
              label: 'Hedefler',
            ),
          ],
        ),
      ),
      floatingActionButton: _selectedIndex == 0 || _selectedIndex == 2
          ? FloatingActionButton.extended(
              onPressed: () {
                if (_selectedIndex == 0) {
                  _islemEkleDialog(context);
                } else {
                  _borcEkleDialog(context);
                }
              },
              icon: const Icon(Icons.add_rounded),
              label: Text(
                _selectedIndex == 0 ? 'İşlem Ekle' : 'Borç / Alacak',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
    );
  }

  Widget _buildHomePage() {
    final theme = Theme.of(context);
    final selectedAccount = _selectedAccountFilterId == null
        ? null
        : accounts.where((a) => a.id == _selectedAccountFilterId).firstOrNull;
    final totalBalanceTry = selectedAccount != null
        ? selectedAccount.balance
        : accounts.fold(0.0, (sum, account) => sum + account.balance);
    final investmentsTry = _getInvestmentsTotalTry();

    return Column(
      children: [
        _buildDashboardHeader(
          theme: theme,
          totalBalanceTry: totalBalanceTry,
          investmentsTry: investmentsTry,
          balanceTitle: selectedAccount != null
              ? '${selectedAccount.name} Bakiyesi'
              : 'Toplam Varlık',
        ),
        if (accounts.isNotEmpty) _buildAccountFilterBar(theme),
        Expanded(child: _buildGroupedIslemListesi()),
      ],
    );
  }

  Widget _buildDashboardHeader({
    required ThemeData theme,
    required double totalBalanceTry,
    required double investmentsTry,
    required String balanceTitle,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    final rawMonth = DateFormat('MMMM yyyy', 'tr_TR').format(_selectedMonth);
    final capitalizedMonth =
        rawMonth.isNotEmpty ? rawMonth[0].toUpperCase() + rawMonth.substring(1) : rawMonth;
    final cycleRange = FinanceCalculator.budgetCycleRange(_selectedMonth, _budgetStartDay);
    final periodSubtitle = _budgetStartDay == 1
        ? null
        : '${DateFormat('d MMM', 'tr_TR').format(cycleRange.start)} – ${DateFormat('d MMM', 'tr_TR').format(cycleRange.end)}';

    final displayBalance = ExchangeRateService().toDisplayCurrency(totalBalanceTry, 'TRY');
    final displayInvestments = ExchangeRateService().toDisplayCurrency(investmentsTry, 'TRY');
    final gelir = _getAylikToplamGelir();
    final gider = _getAylikToplamGider();
    final net = gelir - gider;
    final currency = CurrencyManager();

    final currentAnchor = FinanceCalculator.currentCycleAnchor(_budgetStartDay);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF16324F), Color(0xFF0E2136)]
              : const [FinansAppColors.primary, FinansAppColors.primaryDeep],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: FinansAppColors.primary.withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _monthNavButton(
                icon: Icons.chevron_left_rounded,
                tooltip: 'Önceki dönem',
                onTap: () => setState(() {
                  _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
                }),
              ),
              Expanded(
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          capitalizedMonth,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (!_isCurrentCycle) ...[
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () => setState(() => _selectedMonth = currentAnchor),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                'Bu Ay',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (periodSubtitle != null)
                      Text(
                        periodSubtitle,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                  ],
                ),
              ),
              _monthNavButton(
                icon: Icons.chevron_right_rounded,
                tooltip: 'Sonraki dönem',
                onTap: () => setState(() {
                  _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
                }),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      balanceTitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        currency.format(displayBalance),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                          fontFeatures: kTabularFigures,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (investmentsTry > 0)
                InkWell(
                  onTap: _openInvestments,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Portföy',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          currency.format(displayInvestments),
                          style: const TextStyle(
                            color: Color(0xFFFDE68A),
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            fontFeatures: kTabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _heroMetricTile(
                  label: 'Gelir',
                  value: currency.format(gelir),
                  icon: Icons.arrow_downward_rounded,
                  iconColor: const Color(0xFF6EE7B7),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _heroMetricTile(
                  label: 'Gider',
                  value: currency.format(gider),
                  icon: Icons.arrow_upward_rounded,
                  iconColor: const Color(0xFFFCA5A5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Aylık Net Akış',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${net >= 0 ? '+' : ''}${currency.format(net)}',
                  style: TextStyle(
                    color: net >= 0 ? const Color(0xFF6EE7B7) : const Color(0xFFFCA5A5),
                    fontSize: 13,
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

  Widget _monthNavButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.white.withValues(alpha: onTap != null ? 0.14 : 0.05),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(
              icon,
              color: Colors.white.withValues(alpha: onTap != null ? 1.0 : 0.35),
              size: 22,
            ),
          ),
        ),
      ),
    );
  }

  Widget _heroMetricTile({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      fontFeatures: kTabularFigures,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountFilterBar(ThemeData theme) {
    final currency = CurrencyManager();
    final rateService = ExchangeRateService();

    return SizedBox(
      height: 54,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: accounts.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            final selected = _selectedAccountFilterId == null;
            return FilterChip(
              label: const Text('Tümü'),
              selected: selected,
              showCheckmark: false,
              avatar: Icon(
                Icons.grid_view_rounded,
                size: 16,
                color: selected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
              onSelected: (_) => setState(() => _selectedAccountFilterId = null),
              selectedColor: theme.colorScheme.primary.withValues(alpha: 0.14),
              side: BorderSide(
                color: selected ? theme.colorScheme.primary : theme.dividerColor,
              ),
              labelStyle: TextStyle(
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? theme.colorScheme.primary : theme.colorScheme.onSurface,
              ),
            );
          }

          final account = accounts[index - 1];
          final selected = _selectedAccountFilterId == account.id;
          final displayBalance = rateService.toDisplayCurrency(account.balance, 'TRY');

          return FilterChip(
            selected: selected,
            showCheckmark: false,
            onSelected: (_) => setState(() {
              _selectedAccountFilterId = selected ? null : account.id;
            }),
            selectedColor: account.color.withValues(alpha: 0.14),
            side: BorderSide(
              color: selected ? account.color : theme.dividerColor,
              width: selected ? 1.5 : 1,
            ),
            avatar: Icon(account.iconData, size: 16, color: account.color),
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  account.name,
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  currency.format(displayBalance),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    fontFeatures: kTabularFigures,
                    color: account.balance >= 0
                        ? FinansAppColors.incomeGreen
                        : FinansAppColors.expenseRed,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildGroupedIslemListesi() {
    final theme = Theme.of(context);
    final currency = CurrencyManager();
    final rateService = ExchangeRateService();

    if (_aylikIslemler.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 40,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                _selectedAccountFilterId != null
                    ? 'Bu hesapta bu dönem işlem yok'
                    : 'Bu dönemde henüz işlem yok',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Gelir, gider, taksit veya transfer eklemek için "İşlem Ekle" butonunu kullanın.',
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final grouped = _gruplanmisIslemler();
    final dates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      itemCount: dates.length,
      itemBuilder: (context, dateIndex) {
        final date = dates[dateIndex];
        final dayItems = grouped[date]!;

        final dayNet = dayItems.where((i) => !i.isTransfer).fold(0.0, (sum, i) {
          final amt = rateService.toDisplayCurrency(i.tutar, i.currencyCode);
          return sum + (i.tip == 'gelir' ? amt : -amt);
        });

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatGunBasligi(date),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                    ),
                  ),
                  Text(
                    '${dayNet >= 0 ? '+' : ''}${currency.format(dayNet)}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: kTabularFigures,
                      color: dayNet >= 0
                          ? FinansAppColors.incomeGreen
                          : FinansAppColors.expenseRed,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: theme.dividerColor),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: List.generate(dayItems.length, (i) {
                  final islem = dayItems[i];
                  final isLast = i == dayItems.length - 1;
                  return _buildTransactionRow(
                    islem: islem,
                    theme: theme,
                    currency: currency,
                    rateService: rateService,
                    showDivider: !isLast,
                  );
                }),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTransactionRow({
    required Islem islem,
    required ThemeData theme,
    required CurrencyManager currency,
    required ExchangeRateService rateService,
    required bool showDivider,
  }) {
    final originalIndex = islemler.indexOf(islem);
    final isIncome = islem.tip == 'gelir';
    final displayAmount = rateService.toDisplayCurrency(islem.tutar, islem.currencyCode);
    final accName = _accountNameMap[islem.accountId];
    final pastelBg = FinansAppColors.pastelForCategory(islem.kategori);
    final pastelFg = FinansAppColors.foregroundForCategory(islem.kategori);
    final amountColor = islem.isTransfer
        ? theme.colorScheme.primary
        : (isIncome ? FinansAppColors.incomeGreen : FinansAppColors.expenseRed);

    return Dismissible(
      key: ValueKey('${islem.id}_$originalIndex'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        color: FinansAppColors.expenseRed,
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Sil',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
            SizedBox(width: 8),
            Icon(Icons.delete_outline_rounded, color: Colors.white, size: 24),
          ],
        ),
      ),
      onDismissed: (_) => _deleteTransactionWithUndo(islem),
      child: InkWell(
        onTap: () {
          if (originalIndex != -1) {
            _islemDuzenleDialog(context, originalIndex);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: showDivider
              ? BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: theme.dividerColor, width: 1),
                  ),
                )
              : null,
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: pastelBg,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(islem.iconData, color: pastelFg, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            islem.kategori,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (islem.isInstallment) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${islem.installmentIndex}/${islem.installmentTotal}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                        if (islem.isRecurring) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.repeat_rounded,
                            size: 14,
                            color: theme.colorScheme.primary,
                          ),
                        ],
                        if (islem.imagePath != null) ...[
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: () => _showImageDialog(context, islem.imagePath!),
                            child: Icon(
                              Icons.receipt_outlined,
                              size: 15,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (islem.aciklama != null && islem.aciklama!.isNotEmpty)
                          islem.aciklama!,
                        if (accName != null) accName,
                        DateFormat('HH:mm').format(islem.tarih),
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (islem.tags.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        children: islem.tags
                            .map((t) => Text(
                                  '#$t',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: theme.colorScheme.primary,
                                  ),
                                ))
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${isIncome ? '+' : '-'}${currency.format(displayAmount)}',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: kTabularFigures,
                      color: amountColor,
                    ),
                  ),
                  if (islem.currencyCode != currency.currencyCode)
                    Text(
                      currency.formatWithCode(islem.tutar, islem.currencyCode),
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFeatures: kTabularFigures,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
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
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const [Color(0xFF16324F), Color(0xFF0E2136)]
                    : const [FinansAppColors.primary, FinansAppColors.primaryDeep],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.account_balance_wallet_rounded,
                    size: 36,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Cüzdan',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Kişisel Bütçe & Yatırım Yönetimi',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                _drawerItem(
                  icon: Icons.receipt_long_rounded,
                  label: 'İşlemler',
                  selected: _selectedIndex == 0,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _selectedIndex = 0);
                  },
                ),
                _drawerItem(
                  icon: Icons.pie_chart_rounded,
                  label: 'Analiz & Bütçe',
                  selected: _selectedIndex == 1,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _selectedIndex = 1);
                  },
                ),
                _drawerItem(
                  icon: Icons.account_balance_wallet_rounded,
                  label: 'Borç Defteri',
                  selected: _selectedIndex == 2,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _selectedIndex = 2);
                  },
                ),
                _drawerItem(
                  icon: Icons.savings_rounded,
                  label: 'Birikim Hedefleri',
                  selected: _selectedIndex == 3,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _selectedIndex = 3);
                  },
                ),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.diamond_outlined, color: FinansAppColors.warningAmber),
                  title: const Text('Altın & Yatırım Portföyü'),
                  onTap: () {
                    Navigator.pop(context);
                    _openInvestments();
                  },
                ),
                ListTile(
                  leading: Icon(Icons.subscriptions_outlined, color: theme.colorScheme.primary),
                  title: const Text('Abonelik & Taksitler'),
                  onTap: () {
                    Navigator.pop(context);
                    _openSubscriptions();
                  },
                ),
                ListTile(
                  leading: Icon(Icons.settings_outlined, color: theme.colorScheme.primary),
                  title: const Text('Ayarlar & Yedekleme'),
                  onTap: () {
                    Navigator.pop(context);
                    _openSettings();
                  },
                ),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  leading: Icon(
                    isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  title: const Text('Karanlık Mod'),
                  trailing: Switch(
                    value: isDark,
                    onChanged: (value) => themeManager.setTheme(value),
                    activeThumbColor: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _drawerItem({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return ListTile(
      selected: selected,
      selectedTileColor: theme.colorScheme.primary.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      leading: Icon(
        icon,
        color: selected
            ? theme.colorScheme.primary
            : theme.colorScheme.onSurface.withValues(alpha: 0.65),
      ),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? theme.colorScheme.primary : theme.colorScheme.onSurface,
        ),
      ),
      onTap: onTap,
    );
  }

  Future<void> _islemEkleDialog(BuildContext context) async {
    await DefaultsService.ensureDefaultAccounts(_accountsBox);
    if (accounts.isEmpty) _loadAccounts();
    if (!context.mounted) return;

    final initialAccountId = _selectedAccountFilterId ??
        (accounts.isNotEmpty ? accounts.first.id : 'default_cash');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddTransactionSheet(
        accounts: accounts,
        gelirKategorileri: gelirKategorileri,
        giderKategorileri: giderKategorileri,
        initialAccountId: initialAccountId,
        onPickImage: _showImagePickerBottomSheet,
        onSave: (yeniIslemler, {splitDebts = const []}) async {
          setState(() {
            for (final islem in yeniIslemler.reversed) {
              islemler.insert(0, islem);
            }
          });
          await _verileriKaydet();
          _updateAccountBalances();

          if (splitDebts.isNotEmpty) {
            final debtsBox = Hive.box('debts');
            for (final d in splitDebts) {
              await debtsBox.put(d.id, d.toJson());
            }
            if (mounted) setState(() => _debtEpoch++);
          }

          if (!mounted) return;
          final isTransfer = yeniIslemler.any((e) => e.isTransfer);
          final isInstallment = yeniIslemler.length > 1 && yeniIslemler.first.isInstallment;
          String message;
          if (isTransfer) {
            message = 'Transfer kaydedildi';
          } else if (isInstallment) {
            message = '${yeniIslemler.length} taksitli harcama planlandı';
          } else if (splitDebts.isNotEmpty) {
            message = 'İşlem kaydedildi · ${splitDebts.length} alacak eklendi';
          } else {
            message = 'İşlem kaydedildi';
          }

          ScaffoldMessenger.of(this.context).showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: isTransfer
                  ? FinansAppColors.primary
                  : (yeniIslemler.first.tip == 'gelir'
                      ? FinansAppColors.incomeGreen
                      : FinansAppColors.expenseRed),
              duration: const Duration(seconds: 3),
            ),
          );
        },
      ),
    );
  }

  void _islemDuzenleDialog(BuildContext context, int index) {
    if (index < 0 || index >= islemler.length) return;
    final mevcutIslem = islemler[index];
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EditTransactionSheet(
        islem: mevcutIslem,
        accounts: accounts,
        gelirKategorileri: gelirKategorileri,
        giderKategorileri: giderKategorileri,
        onPickImage: _showImagePickerBottomSheet,
        onSave: (updated) async {
          setState(() {
            islemler[index] = updated;
          });
          await _verileriKaydet();
          _updateAccountBalances();
          if (!mounted) return;
          ScaffoldMessenger.of(this.context).showSnackBar(
            SnackBar(
              content: const Text('İşlem güncellendi'),
              backgroundColor: updated.tip == 'gelir'
                  ? FinansAppColors.incomeGreen
                  : FinansAppColors.expenseRed,
            ),
          );
        },
      ),
    );
  }

  void _borcEkleDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddDebtSheet(
        onSave: (newDebt) {
          Hive.box('debts').put(newDebt.id, newDebt.toJson());
          if (!mounted) return;
          setState(() => _debtEpoch++);
          ScaffoldMessenger.of(this.context).showSnackBar(
            SnackBar(
              content: Text(
                newDebt.type == 'Lent' ? 'Alacak eklendi' : 'Borç eklendi',
              ),
              backgroundColor: newDebt.type == 'Lent'
                  ? FinansAppColors.incomeGreen
                  : FinansAppColors.expenseRed,
            ),
          );
        },
      ),
    );
  }

  void _showImageDialog(BuildContext context, String imagePath) {
    showDialog(
      context: context,
      builder: (dialogCtx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                child: SafeReceiptImage(
                  imagePath: imagePath,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            Positioned(
              top: 12,
              right: 12,
              child: IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                onPressed: () => Navigator.pop(dialogCtx),
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showImagePickerBottomSheet(
    BuildContext context,
    ImagePicker imagePicker,
    void Function(String) onImageSelected,
  ) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Fiş / Fotoğraf Seç',
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _pickerOption(
                      theme: theme,
                      icon: Icons.camera_alt_rounded,
                      label: 'Kamera',
                      onTap: () async {
                        Navigator.pop(sheetCtx);
                        final image = await imagePicker.pickImage(
                          source: ImageSource.camera,
                          imageQuality: 80,
                        );
                        if (image != null) {
                          final savedPath =
                              await ReceiptStorageService.persistReceiptImage(image.path);
                          onImageSelected(savedPath);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _pickerOption(
                      theme: theme,
                      icon: Icons.photo_library_rounded,
                      label: 'Galeri',
                      onTap: () async {
                        Navigator.pop(sheetCtx);
                        final image = await imagePicker.pickImage(
                          source: ImageSource.gallery,
                          imageQuality: 80,
                        );
                        if (image != null) {
                          final savedPath =
                              await ReceiptStorageService.persistReceiptImage(image.path);
                          onImageSelected(savedPath);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pickerOption({
    required ThemeData theme,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final color = theme.colorScheme.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 22),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 38, color: color),
            const SizedBox(height: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
