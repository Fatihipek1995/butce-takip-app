import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../services/currency_service.dart';
import '../theme/app_theme.dart';

/// Bellek sızıntısız (controller'ları dispose edilen) Borç/Alacak ekleme formu
class AddDebtSheet extends StatefulWidget {
  final ValueChanged<DebtItem> onSave;

  const AddDebtSheet({super.key, required this.onSave});

  @override
  State<AddDebtSheet> createState() => _AddDebtSheetState();
}

class _AddDebtSheetState extends State<AddDebtSheet> {
  String _selectedType = 'Borrowed';
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 7));
  late String _currencyCode;
  final _personController = TextEditingController();
  final _amountController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _currencyCode = CurrencyManager().currencyCode;
  }

  @override
  void dispose() {
    _personController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _submit() {
    final person = _personController.text.trim();
    final tutar = double.tryParse(
      _amountController.text.replaceAll(',', '.').replaceAll(RegExp(r'\s'), ''),
    );

    if (person.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lütfen kişi adı girin'),
          backgroundColor: FinansAppColors.expenseRed,
        ),
      );
      return;
    }

    if (tutar == null || tutar <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lütfen geçerli bir tutar girin'),
          backgroundColor: FinansAppColors.expenseRed,
        ),
      );
      return;
    }

    final newDebt = DebtItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      personName: person,
      amount: tutar,
      type: _selectedType,
      dueDate: _selectedDate,
      isPaid: false,
      currencyCode: _currencyCode,
    );

    widget.onSave(newDebt);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final tipColor = _selectedType == 'Lent'
        ? FinansAppColors.incomeGreen
        : FinansAppColors.expenseRed;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Yeni Borç / Alacak',
                        style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isDark
                        ? theme.colorScheme.surfaceContainerHighest
                        : FinansAppColors.backgroundGray,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      _typeButton(
                        label: 'Borç',
                        type: 'Borrowed',
                        icon: Icons.trending_down_rounded,
                        color: FinansAppColors.expenseRed,
                        theme: theme,
                      ),
                      _typeButton(
                        label: 'Alacak',
                        type: 'Lent',
                        icon: Icons.trending_up_rounded,
                        color: FinansAppColors.incomeGreen,
                        theme: theme,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.center,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[\d.,]')),
                  ],
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: tipColor,
                    fontFeatures: kTabularFigures,
                  ),
                  decoration: const InputDecoration(
                    hintText: '0',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: ['TRY', 'USD', 'EUR'].map((code) {
                    final selected = _currencyCode == code;
                    final symbol = CurrencyManager.infoForCode(code).symbol;
                    return ChoiceChip(
                      label: Text('$symbol $code'),
                      selected: selected,
                      onSelected: (_) => setState(() => _currencyCode = code),
                      selectedColor: theme.colorScheme.primary.withValues(alpha: 0.18),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _personController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Kişi veya Kurum Adı',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.calendar_today_outlined, color: tipColor),
                  title: Text(
                    'Vade: ${DateFormat('d MMMM yyyy', 'tr_TR').format(_selectedDate)}',
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  trailing: TextButton(
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime.now().subtract(const Duration(days: 365)),
                        lastDate: DateTime.now().add(const Duration(days: 3650)),
                        locale: const Locale('tr', 'TR'),
                      );
                      if (date != null && mounted) {
                        setState(() => _selectedDate = date);
                      }
                    },
                    child: const Text('Değiştir'),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: tipColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text(
                      'Kaydet',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _typeButton({
    required String label,
    required String type,
    required IconData icon,
    required Color color,
    required ThemeData theme,
  }) {
    final selected = _selectedType == type;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedType = type),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? color : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected
                    ? Colors.white
                    : theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? Colors.white
                      : theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
