import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../services/currency_service.dart';
import '../services/exchange_rate_service.dart';
import '../services/finance_calculator.dart';
import '../theme/app_theme.dart';

typedef SavingsContributionCallback = void Function({
  required double amount,
  required String accountId,
  required String goalName,
  required String currencyCode,
});

class SavingsPage extends StatefulWidget {
  final List<Account> accounts;
  final SavingsContributionCallback? onContribution;

  const SavingsPage({
    super.key,
    this.accounts = const [],
    this.onContribution,
  });

  @override
  State<SavingsPage> createState() => _SavingsPageState();
}

class _SavingsPageState extends State<SavingsPage> {
  late Box _savingsBox;
  List<SavingsGoal> _goals = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _savingsBox = Hive.box('savings');
    _loadGoals();
  }

  void _loadGoals() {
    try {
      final list = _savingsBox.values
          .map((v) {
            try {
              return v is Map ? SavingsGoal.fromJson(v) : null;
            } catch (_) {
              return null;
            }
          })
          .whereType<SavingsGoal>()
          .toList()
        ..sort((a, b) => a.deadline.compareTo(b.deadline));
      setState(() {
        _goals = list;
        _loading = false;
      });
    } catch (e) {
      debugPrint('Savings load error: $e');
      setState(() => _loading = false);
    }
  }

  Future<void> _saveGoal(SavingsGoal goal) async {
    await _savingsBox.put(goal.id, goal.toJson());
    _loadGoals();
  }

  Future<void> _deleteGoal(SavingsGoal goal) async {
    await _savingsBox.delete(goal.id);
    _loadGoals();
  }

  Future<void> _showAddOrEditGoalDialog({SavingsGoal? existing}) async {
    final result = await showDialog<SavingsGoal>(
      context: context,
      builder: (_) => _SavingsGoalDialog(existing: existing),
    );
    if (result == null || !mounted) return;
    await _saveGoal(result);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(existing == null ? 'Hedef eklendi' : 'Hedef güncellendi'),
        backgroundColor: FinansAppColors.primary,
      ),
    );
  }

  Future<void> _showAddMoneyDialog(SavingsGoal goal) async {
    final result = await showDialog<_ContributionResult>(
      context: context,
      builder: (_) => _AddContributionDialog(
        goal: goal,
        accounts: widget.accounts,
      ),
    );
    if (result == null || !mounted) return;

    final room = goal.targetAmount - goal.currentAmount;
    if (room <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bu hedef zaten tamamlandı.')),
      );
      return;
    }

    final applied = result.amount > room ? room : result.amount;
    await _saveGoal(goal.copyWith(currentAmount: goal.currentAmount + applied));

    if (result.accountId != null && widget.onContribution != null) {
      widget.onContribution!(
        amount: applied,
        accountId: result.accountId!,
        goalName: goal.name,
        currencyCode: goal.currencyCode,
      );
    }

    if (!mounted) return;
    final formatted = CurrencyManager().formatWithCode(applied, goal.currencyCode);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.amount >= room
              ? '$formatted eklendi — Tebrikler, hedef tamamlandı!'
              : '$formatted hedefe eklendi',
        ),
        backgroundColor: FinansAppColors.incomeGreen,
      ),
    );
  }

  void _showEditDeleteSheet(SavingsGoal goal) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: Icon(Icons.add_circle_outline_rounded, color: theme.colorScheme.primary),
              title: const Text('Para Ekle'),
              onTap: () {
                Navigator.pop(ctx);
                _showAddMoneyDialog(goal);
              },
            ),
            ListTile(
              leading: Icon(Icons.edit_outlined, color: theme.colorScheme.primary),
              title: const Text('Hedefi Düzenle'),
              onTap: () {
                Navigator.pop(ctx);
                _showAddOrEditGoalDialog(existing: goal);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: FinansAppColors.expenseRed),
              title: const Text('Sil', style: TextStyle(color: FinansAppColors.expenseRed)),
              onTap: () {
                Navigator.pop(ctx);
                _confirmDelete(goal);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(SavingsGoal goal) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hedefi Sil'),
        content: Text('"${goal.name}" hedefini silmek istediğinize emin misiniz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _deleteGoal(goal);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Hedef silindi')),
                );
              }
            },
            child: const Text('Sil', style: TextStyle(color: FinansAppColors.expenseRed)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rates = ExchangeRateService();
    final currency = CurrencyManager();

    if (_loading) {
      return Center(child: CircularProgressIndicator(color: theme.colorScheme.primary));
    }

    final totalSavedDisplay = _goals.fold(
      0.0,
      (s, g) => s + rates.toDisplayCurrency(g.currentAmount, g.currencyCode),
    );
    final totalTargetDisplay = _goals.fold(
      0.0,
      (s, g) => s + rates.toDisplayCurrency(g.targetAmount, g.currencyCode),
    );
    final overallProgress = totalTargetDisplay > 0
        ? (totalSavedDisplay / totalTargetDisplay).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddOrEditGoalDialog(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Hedef Ekle', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: _goals.isEmpty
          ? Center(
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
                        Icons.savings_outlined,
                        size: 40,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Henüz birikim hedefi yok',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tatil, acil durum fonu veya yeni bir cihaz için hedef belirleyin.',
                      style: theme.textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: theme.dividerColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Toplam Birikim', style: theme.textTheme.bodySmall),
                          Text(
                            '%${(overallProgress * 100).toStringAsFixed(0)}',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        currency.format(totalSavedDisplay),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: kTabularFigures,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: overallProgress,
                          minHeight: 8,
                          backgroundColor: theme.colorScheme.surfaceContainerHighest,
                          valueColor: AlwaysStoppedAnimation<Color>(theme.colorScheme.primary),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Genel hedef: ${currency.format(totalTargetDisplay)} · ${_goals.length} hedef',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                ..._goals.map(_buildGoalCard),
              ],
            ),
    );
  }

  Widget _buildGoalCard(SavingsGoal goal) {
    final theme = Theme.of(context);
    final currency = CurrencyManager();
    final progress = goal.targetAmount > 0
        ? (goal.currentAmount / goal.targetAmount).clamp(0.0, 1.0)
        : 0.0;
    final monthly = FinanceCalculator.monthlySavingsNeeded(goal);
    final behind = FinanceCalculator.isSavingsBehindSchedule(goal);
    final completed = goal.isCompleted;
    final accent = completed
        ? FinansAppColors.incomeGreen
        : (behind ? FinansAppColors.expenseRed : theme.colorScheme.primary);

    return Dismissible(
      key: Key(goal.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: FinansAppColors.expenseRed,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 28),
      ),
      confirmDismiss: (_) async {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Hedefi Sil'),
            content: Text('"${goal.name}" hedefini silmek istediğinize emin misiniz?'),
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
        if (confirm == true) {
          await _deleteGoal(goal);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Hedef silindi')),
            );
          }
        }
        return confirm == true;
      },
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _showEditDeleteSheet(goal),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        completed ? Icons.emoji_events_rounded : goal.iconData,
                        color: accent,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            goal.name,
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Hedef tarih: ${DateFormat('d MMM yyyy', 'tr_TR').format(goal.deadline)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (!completed)
                      FilledButton.tonalIcon(
                        onPressed: () => _showAddMoneyDialog(goal),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Ekle'),
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: FinansAppColors.incomeGreen.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Tamamlandı',
                          style: TextStyle(
                            color: FinansAppColors.incomeGreen,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 9,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Biriken: ${currency.formatWithCode(goal.currentAmount, goal.currencyCode)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: kTabularFigures,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      'Hedef: ${currency.formatWithCode(goal.targetAmount, goal.currencyCode)} (%${(progress * 100).toStringAsFixed(0)})',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFeatures: kTabularFigures,
                      ),
                    ),
                  ],
                ),
                if (!completed) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          behind ? Icons.warning_amber_rounded : Icons.schedule_rounded,
                          color: accent,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            behind
                                ? 'Hedef tarih geçti · Kalan: ${currency.formatWithCode(monthly, goal.currencyCode)}'
                                : 'Aylık ayırman gereken: ${currency.formatWithCode(monthly, goal.currencyCode)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontFeatures: kTabularFigures,
                              color: behind
                                  ? FinansAppColors.expenseRed
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SavingsGoalDialog extends StatefulWidget {
  final SavingsGoal? existing;

  const _SavingsGoalDialog({this.existing});

  @override
  State<_SavingsGoalDialog> createState() => _SavingsGoalDialogState();
}

class _SavingsGoalDialogState extends State<_SavingsGoalDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _targetController;
  late final TextEditingController _currentController;
  late DateTime _selectedDate;
  late String _currencyCode;

  @override
  void initState() {
    super.initState();
    final g = widget.existing;
    _nameController = TextEditingController(text: g?.name ?? '');
    _targetController = TextEditingController(
      text: g != null ? g.targetAmount.toStringAsFixed(g.targetAmount % 1 == 0 ? 0 : 2) : '',
    );
    _currentController = TextEditingController(
      text: g != null ? g.currentAmount.toStringAsFixed(g.currentAmount % 1 == 0 ? 0 : 2) : '0',
    );
    _selectedDate = g?.deadline ?? DateTime.now().add(const Duration(days: 60));
    _currencyCode = g?.currencyCode ?? CurrencyManager().currencyCode;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _targetController.dispose();
    _currentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEdit = widget.existing != null;
    final now = DateTime.now();
    final firstDate = _selectedDate.isBefore(now) ? _selectedDate : now;

    return AlertDialog(
      title: Text(isEdit ? 'Hedefi Düzenle' : 'Yeni Birikim Hedefi'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Hedef Adı',
                hintText: 'Örn: Tatil, Acil Durum Fonu',
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: ['TRY', 'USD', 'EUR'].map((code) {
                final selected = _currencyCode == code;
                final sym = CurrencyManager.infoForCode(code).symbol;
                return ChoiceChip(
                  label: Text('$sym $code'),
                  selected: selected,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _currencyCode = code),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _targetController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))],
              decoration: InputDecoration(
                labelText: 'Hedef Tutar (${CurrencyManager.infoForCode(_currencyCode).symbol})',
              ),
            ),
            if (isEdit) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _currentController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))],
                decoration: InputDecoration(
                  labelText: 'Mevcut Biriken (${CurrencyManager.infoForCode(_currencyCode).symbol})',
                ),
              ),
            ],
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Hedef Tarih: ${DateFormat('d MMM yyyy', 'tr_TR').format(_selectedDate)}',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              trailing: Icon(Icons.calendar_today_outlined, color: theme.colorScheme.primary),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _selectedDate.isBefore(firstDate) ? firstDate : _selectedDate,
                  firstDate: firstDate,
                  lastDate: DateTime.now().add(const Duration(days: 365 * 10)),
                  locale: const Locale('tr', 'TR'),
                );
                if (picked != null && mounted) {
                  setState(() => _selectedDate = picked);
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        ElevatedButton(
          onPressed: () {
            final name = _nameController.text.trim();
            final target = double.tryParse(
              _targetController.text.replaceAll(',', '.').replaceAll(RegExp(r'\s'), ''),
            );
            final current = double.tryParse(
                  _currentController.text.replaceAll(',', '.').replaceAll(RegExp(r'\s'), ''),
                ) ??
                0.0;
            if (name.isEmpty || target == null || target <= 0) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Lütfen geçerli ad ve hedef tutar girin'),
                  backgroundColor: FinansAppColors.expenseRed,
                ),
              );
              return;
            }
            final goal = isEdit
                ? widget.existing!.copyWith(
                    name: name,
                    targetAmount: target,
                    currentAmount: current.clamp(0.0, target),
                    deadline: _selectedDate,
                    currencyCode: _currencyCode,
                  )
                : SavingsGoal(
                    id: DateTime.now().microsecondsSinceEpoch.toString(),
                    name: name,
                    targetAmount: target,
                    currentAmount: 0,
                    deadline: _selectedDate,
                    currencyCode: _currencyCode,
                  );
            Navigator.pop(context, goal);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: theme.colorScheme.primary,
            foregroundColor: theme.colorScheme.onPrimary,
          ),
          child: const Text('Kaydet'),
        ),
      ],
    );
  }
}

class _ContributionResult {
  final double amount;
  final String? accountId;
  const _ContributionResult({required this.amount, this.accountId});
}

class _AddContributionDialog extends StatefulWidget {
  final SavingsGoal goal;
  final List<Account> accounts;

  const _AddContributionDialog({
    required this.goal,
    required this.accounts,
  });

  @override
  State<_AddContributionDialog> createState() => _AddContributionDialogState();
}

class _AddContributionDialogState extends State<_AddContributionDialog> {
  final _amountController = TextEditingController();
  String? _selectedAccountId;
  bool _deductFromAccount = true;

  @override
  void initState() {
    super.initState();
    _selectedAccountId = widget.accounts.isNotEmpty ? widget.accounts.first.id : null;
    _deductFromAccount = widget.accounts.isNotEmpty;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final symbol = CurrencyManager.infoForCode(widget.goal.currencyCode).symbol;

    return AlertDialog(
      title: Text('Para Ekle: ${widget.goal.name}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _amountController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))],
              decoration: InputDecoration(labelText: 'Tutar ($symbol)'),
            ),
            if (widget.accounts.isNotEmpty) ...[
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hesaptan düş', style: TextStyle(fontSize: 14)),
                value: _deductFromAccount,
                onChanged: (v) => setState(() => _deductFromAccount = v),
              ),
              if (_deductFromAccount) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedAccountId,
                  decoration: const InputDecoration(labelText: 'Hesap Seç'),
                  items: widget.accounts
                      .map((a) => DropdownMenuItem(value: a.id, child: Text(a.name)))
                      .toList(),
                  onChanged: (v) => setState(() => _selectedAccountId = v),
                ),
              ],
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        ElevatedButton(
          onPressed: () {
            final amount = double.tryParse(
              _amountController.text.replaceAll(',', '.').replaceAll(RegExp(r'\s'), ''),
            );
            if (amount == null || amount <= 0) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Geçerli bir tutar girin'),
                  backgroundColor: FinansAppColors.expenseRed,
                ),
              );
              return;
            }
            Navigator.pop(
              context,
              _ContributionResult(
                amount: amount,
                accountId: _deductFromAccount ? _selectedAccountId : null,
              ),
            );
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: theme.colorScheme.primary,
            foregroundColor: theme.colorScheme.onPrimary,
          ),
          child: const Text('Ekle'),
        ),
      ],
    );
  }
}
