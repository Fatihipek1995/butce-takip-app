import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../models/models.dart';
import '../services/currency_service.dart';
import '../services/exchange_rate_service.dart';
import '../theme/app_theme.dart';

/// Hesap ekleme, düzenleme (kredi kartı kesim & son ödeme günü dahil) ve silme sayfası
class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key});

  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  late Box _accountsBox;
  List<Account> _accounts = [];

  @override
  void initState() {
    super.initState();
    _accountsBox = Hive.box('accounts');
    _loadAccounts();
  }

  void _loadAccounts() {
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
    setState(() => _accounts = loaded);
  }

  Future<void> _showAccountDialog({Account? existing}) async {
    final result = await showDialog<Account>(
      context: context,
      builder: (_) => _AccountEditorDialog(existing: existing),
    );
    if (result == null || !mounted) return;
    await _accountsBox.put(result.id, result.toJson());
    _loadAccounts();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          existing == null ? '${result.name} eklendi' : '${result.name} güncellendi',
        ),
        backgroundColor: FinansAppColors.primary,
      ),
    );
  }

  Future<void> _deleteAccount(Account account) async {
    if (_accounts.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('En az bir hesap bulunmalıdır'),
          backgroundColor: FinansAppColors.expenseRed,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hesabı Sil'),
        content: Text('"${account.name}" hesabını silmek istediğinize emin misiniz?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('İptal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil', style: TextStyle(color: FinansAppColors.expenseRed)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _accountsBox.delete(account.id);
    _loadAccounts();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = CurrencyManager();
    final rates = ExchangeRateService();

    return Scaffold(
      appBar: AppBar(title: const Text('Hesap Yönetimi')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAccountDialog(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Hesap Ekle', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        itemCount: _accounts.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final acc = _accounts[index];
          final displayBal = rates.toDisplayCurrency(acc.balance, 'TRY');
          final cardCycleInfo = acc.type == 'CreditCard' &&
                  (acc.statementDay != null || acc.dueDay != null)
              ? [
                  if (acc.statementDay != null) 'Kesim: ${acc.statementDay}. gün',
                  if (acc.dueDay != null) 'Son Ödeme: ${acc.dueDay}. gün',
                ].join(' · ')
              : null;

          return Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: acc.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(acc.iconData, color: acc.color),
              ),
              title: Text(
                acc.name,
                style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_typeLabel(acc.type)} · ${currency.format(displayBal)}',
                    style: theme.textTheme.bodySmall?.copyWith(fontFeatures: kTabularFigures),
                  ),
                  if (cardCycleInfo != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        cardCycleInfo,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _showAccountDialog(existing: acc),
                    tooltip: 'Düzenle',
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: FinansAppColors.expenseRed),
                    onPressed: () => _deleteAccount(acc),
                    tooltip: 'Sil',
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _typeLabel(String type) {
    switch (type) {
      case 'Bank':
        return 'Banka Hesabı';
      case 'CreditCard':
        return 'Kredi Kartı';
      case 'Cash':
      default:
        return 'Nakit / Cüzdan';
    }
  }
}

class _AccountEditorDialog extends StatefulWidget {
  final Account? existing;

  const _AccountEditorDialog({this.existing});

  @override
  State<_AccountEditorDialog> createState() => _AccountEditorDialogState();
}

class _AccountEditorDialogState extends State<_AccountEditorDialog> {
  late final TextEditingController _nameController;
  late String _type;
  late int _colorValue;
  late int _iconCode;
  int? _statementDay;
  int? _dueDay;

  static const _colors = [
    Color(0xFF10B981),
    Color(0xFF1E88E5),
    Color(0xFFEF4444),
    Color(0xFF8B5CF6),
    Color(0xFFF59E0B),
    Color(0xFF06B6D4),
  ];

  static const _typeOptions = [
    ('Cash', 'Nakit', Icons.account_balance_wallet),
    ('Bank', 'Banka', Icons.account_balance),
    ('CreditCard', 'Kredi Kartı', Icons.credit_card),
  ];

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    _nameController = TextEditingController(text: a?.name ?? '');
    _type = a?.type ?? 'Bank';
    _colorValue = a?.colorValue ?? _colors.first.toARGB32();
    _iconCode = a?.iconCode ?? Icons.account_balance.codePoint;
    _statementDay = a?.statementDay;
    _dueDay = a?.dueDay;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEdit = widget.existing != null;

    return AlertDialog(
      title: Text(isEdit ? 'Hesabı Düzenle' : 'Yeni Hesap'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Hesap Adı',
                hintText: 'Örn: Ziraat Bankası, Bonus Kart',
              ),
            ),
            const SizedBox(height: 16),
            Text('Hesap Türü', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _typeOptions.map((opt) {
                final selected = _type == opt.$1;
                return ChoiceChip(
                  avatar: Icon(opt.$3, size: 16),
                  label: Text(opt.$2),
                  selected: selected,
                  onSelected: (_) => setState(() {
                    _type = opt.$1;
                    _iconCode = opt.$3.codePoint;
                  }),
                );
              }).toList(),
            ),
            if (_type == 'CreditCard') ...[
              const SizedBox(height: 16),
              Text('Ekstre & Son Ödeme Günü', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      initialValue: _statementDay,
                      decoration: const InputDecoration(
                        labelText: 'Kesim Günü',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<int?>(value: null, child: Text('Seçilmedi')),
                        ...List.generate(
                          28,
                          (i) => DropdownMenuItem<int?>(
                            value: i + 1,
                            child: Text('Ayın ${i + 1}. günü'),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => _statementDay = v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      initialValue: _dueDay,
                      decoration: const InputDecoration(
                        labelText: 'Son Ödeme',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<int?>(value: null, child: Text('Seçilmedi')),
                        ...List.generate(
                          28,
                          (i) => DropdownMenuItem<int?>(
                            value: i + 1,
                            child: Text('Ayın ${i + 1}. günü'),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => _dueDay = v),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Text('Renk', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              children: _colors.map((c) {
                final selected = _colorValue == c.toARGB32();
                return GestureDetector(
                  onTap: () => setState(() => _colorValue = c.toARGB32()),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(color: theme.colorScheme.onSurface, width: 2.5)
                          : null,
                    ),
                    child: selected
                        ? const Icon(Icons.check, color: Colors.white, size: 18)
                        : null,
                  ),
                );
              }).toList(),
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
            if (name.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Lütfen hesap adı girin'),
                  backgroundColor: FinansAppColors.expenseRed,
                ),
              );
              return;
            }
            final acc = isEdit
                ? widget.existing!.copyWith(
                    name: name,
                    type: _type,
                    iconCode: _iconCode,
                    colorValue: _colorValue,
                    statementDay: _type == 'CreditCard' ? _statementDay : null,
                    clearStatementDay: _type != 'CreditCard' || _statementDay == null,
                    dueDay: _type == 'CreditCard' ? _dueDay : null,
                    clearDueDay: _type != 'CreditCard' || _dueDay == null,
                  )
                : Account(
                    id: 'acc_${DateTime.now().microsecondsSinceEpoch}',
                    name: name,
                    type: _type,
                    balance: 0.0,
                    iconCode: _iconCode,
                    colorValue: _colorValue,
                    statementDay: _type == 'CreditCard' ? _statementDay : null,
                    dueDay: _type == 'CreditCard' ? _dueDay : null,
                  );
            Navigator.pop(context, acc);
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
