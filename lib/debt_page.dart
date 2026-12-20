import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

import 'models/models.dart';
import 'services/currency_service.dart';
import 'services/exchange_rate_service.dart';
import 'theme/app_theme.dart';

typedef DebtPaidCallback = void Function({
  required DebtItem debt,
  required String accountId,
  required bool createTransaction,
});

class DebtPage extends StatefulWidget {
  final List<Account> accounts;
  final DebtPaidCallback? onDebtPaid;

  const DebtPage({
    super.key,
    this.accounts = const [],
    this.onDebtPaid,
  });

  @override
  State<DebtPage> createState() => _DebtPageState();
}

class _DebtPageState extends State<DebtPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late Box _debtsBox;
  List<DebtItem> _debts = [];
  bool _yukleniyor = true;
  bool _showPaid = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _debtsBox = Hive.box('debts');
    _verileriYukle();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _verileriYukle() async {
    try {
      final allDebts = _debtsBox.values.toList();
      final loaded = allDebts
          .map((item) {
            try {
              if (item is Map) return DebtItem.fromJson(item);
              return null;
            } catch (e) {
              debugPrint('Borç parse hatası: $e');
              return null;
            }
          })
          .whereType<DebtItem>()
          .toList()
        ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

      if (mounted) {
        setState(() {
          _debts = loaded;
          _yukleniyor = false;
        });
      }
    } catch (e) {
      debugPrint('Borç verileri yükleme hatası: $e');
      if (mounted) setState(() => _yukleniyor = false);
    }
  }

  Future<void> _saveSingleDebt(DebtItem debt) async {
    await _debtsBox.put(debt.id, debt.toJson());
    await _verileriYukle();
  }

  Future<void> _deleteDebt(DebtItem debt) async {
    await _debtsBox.delete(debt.id);
    await _verileriYukle();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${debt.personName} kaydı silindi'),
          backgroundColor: FinansAppColors.primary,
        ),
      );
    }
  }

  List<DebtItem> _filteredByType(String type) {
    return _debts.where((d) {
      if (d.type != type) return false;
      return _showPaid ? true : !d.isPaid;
    }).toList();
  }

  double _activeTotalInDisplayCurrency(String type) {
    final rates = ExchangeRateService();
    return _debts
        .where((d) => d.type == type && !d.isPaid)
        .fold(0.0, (s, d) => s + rates.toDisplayCurrency(d.amount, d.currencyCode));
  }

  Future<void> _markAsPaid(DebtItem debt) async {
    final theme = Theme.of(context);
    final accounts = widget.accounts;
    String? selectedAccountId = accounts.isNotEmpty ? accounts.first.id : null;
    bool createTxn = accounts.isNotEmpty;
    final currency = CurrencyManager();

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheet) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 14,
                  bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Ödendi olarak işaretle',
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${debt.personName} · ${currency.formatWithCode(debt.amount, debt.currencyCode)}',
                      style: theme.textTheme.bodyMedium,
                    ),
                    if (accounts.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          debt.type == 'Lent'
                              ? 'Gelir işlemi oluştur'
                              : 'Gider işlemi oluştur',
                        ),
                        subtitle: const Text('Seçilen hesabın bakiyesine yansıt'),
                        value: createTxn,
                        activeThumbColor: theme.colorScheme.primary,
                        onChanged: (v) => setSheet(() => createTxn = v),
                      ),
                      if (createTxn) ...[
                        const SizedBox(height: 8),
                        Text('Hesap', style: theme.textTheme.labelLarge),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: accounts.map((a) {
                            final selected = a.id == selectedAccountId;
                            return ChoiceChip(
                              avatar: Icon(a.iconData, size: 16, color: a.color),
                              label: Text(a.name),
                              selected: selected,
                              onSelected: (_) => setSheet(() => selectedAccountId = a.id),
                              selectedColor: a.color.withValues(alpha: 0.2),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.colorScheme.primary,
                          foregroundColor: theme.colorScheme.onPrimary,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Onayla',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('İptal'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (confirmed != true) return;

    await _saveSingleDebt(debt.copyWith(isPaid: true));

    if (createTxn && selectedAccountId != null && widget.onDebtPaid != null) {
      widget.onDebtPaid!(
        debt: debt,
        accountId: selectedAccountId!,
        createTransaction: true,
      );
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${debt.type == 'Lent' ? 'Alacak' : 'Borç'} ödendi olarak işaretlendi',
          ),
          backgroundColor: FinansAppColors.incomeGreen,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = CurrencyManager();

    if (_yukleniyor) {
      return Center(child: CircularProgressIndicator(color: theme.colorScheme.primary));
    }

    final totalLent = _activeTotalInDisplayCurrency('Lent');
    final totalBorrowed = _activeTotalInDisplayCurrency('Borrowed');
    final paidCount = _debts.where((d) => d.isPaid).length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: _summaryPill(
                  theme: theme,
                  label: 'Toplam Alacak',
                  value: currency.format(totalLent),
                  color: FinansAppColors.incomeGreen,
                  icon: Icons.trending_up_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _summaryPill(
                  theme: theme,
                  label: 'Toplam Borç',
                  value: currency.format(totalBorrowed),
                  color: FinansAppColors.expenseRed,
                  icon: Icons.trending_down_rounded,
                ),
              ),
            ],
          ),
        ),
        if (paidCount > 0)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                FilterChip(
                  label: Text('Ödenenleri Göster ($paidCount)'),
                  selected: _showPaid,
                  onSelected: (v) => setState(() => _showPaid = v),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
        Material(
          color: theme.colorScheme.surface,
          child: TabBar(
            controller: _tabController,
            labelColor: theme.colorScheme.primary,
            unselectedLabelColor: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            indicatorColor: theme.colorScheme.primary,
            indicatorWeight: 3,
            tabs: [
              Tab(
                text: 'Alacaklarım (${_filteredByType('Lent').length})',
              ),
              Tab(
                text: 'Borçlarım (${_filteredByType('Borrowed').length})',
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildDebtList(_filteredByType('Lent'), FinansAppColors.incomeGreen, theme),
              _buildDebtList(_filteredByType('Borrowed'), FinansAppColors.expenseRed, theme),
            ],
          ),
        ),
      ],
    );
  }

  Widget _summaryPill({
    required ThemeData theme,
    required String label,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.bodySmall),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: kTabularFigures,
                      color: color,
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

  Widget _buildDebtList(List<DebtItem> debts, Color color, ThemeData theme) {
    final currency = CurrencyManager();
    final rates = ExchangeRateService();

    if (debts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.account_balance_wallet_outlined, size: 38, color: color),
              ),
              const SizedBox(height: 16),
              Text(
                'Henüz kayıt yok',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Yeni borç veya alacak eklemek için alttaki butonu kullanın.',
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: debts.length,
      itemBuilder: (context, index) {
        final debt = debts[index];
        final dueOnly = DateTime(debt.dueDate.year, debt.dueDate.month, debt.dueDate.day);
        final isOverdue = dueOnly.isBefore(today) && !debt.isPaid;
        final displayAmount = rates.toDisplayCurrency(debt.amount, debt.currencyCode);

        return Dismissible(
          key: Key(debt.id),
          direction: DismissDirection.endToStart,
          background: Container(
            margin: const EdgeInsets.only(bottom: 10),
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              color: FinansAppColors.expenseRed,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 28),
          ),
          confirmDismiss: (_) async {
            return await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Kaydı Sil'),
                content: Text('${debt.personName} kaydını silmek istediğinize emin misiniz?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('İptal'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Sil', style: TextStyle(color: FinansAppColors.expenseRed)),
                  ),
                ],
              ),
            );
          },
          onDismissed: (_) => _deleteDebt(debt),
          child: Opacity(
            opacity: debt.isPaid ? 0.65 : 1.0,
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isOverdue
                      ? FinansAppColors.expenseRed.withValues(alpha: 0.5)
                      : theme.dividerColor,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: (debt.isPaid ? Colors.grey : color).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      debt.isPaid
                          ? Icons.check_circle_outline_rounded
                          : (debt.type == 'Lent'
                              ? Icons.arrow_upward_rounded
                              : Icons.arrow_downward_rounded),
                      color: debt.isPaid ? Colors.grey : color,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          debt.personName,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            decoration: debt.isPaid ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Vade: ${DateFormat('d MMMM yyyy', 'tr_TR').format(debt.dueDate)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: isOverdue ? FinansAppColors.expenseRed : null,
                            fontWeight: isOverdue ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                        if (isOverdue)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: FinansAppColors.expenseRed.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'Vadesi geçmiş',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: FinansAppColors.expenseRed,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        currency.format(displayAmount),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: kTabularFigures,
                          color: debt.isPaid ? Colors.grey : color,
                        ),
                      ),
                      if (debt.currencyCode != currency.currencyCode)
                        Text(
                          currency.formatWithCode(debt.amount, debt.currencyCode),
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontFeatures: kTabularFigures,
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                      if (!debt.isPaid)
                        TextButton(
                          onPressed: () => _markAsPaid(debt),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            minimumSize: const Size(0, 30),
                          ),
                          child: const Text(
                            'Ödendi',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Ödendi',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: FinansAppColors.incomeGreen,
                              fontWeight: FontWeight.w700,
                            ),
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
  }
}
