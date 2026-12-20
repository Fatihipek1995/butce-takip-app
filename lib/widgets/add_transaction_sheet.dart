import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../services/currency_service.dart';
import '../services/exchange_rate_service.dart';
import '../services/finance_calculator.dart';
import '../theme/app_theme.dart';
import 'receipt_image.dart';

/// Modern yeni işlem / transfer / taksit / alman usulü bölüşme bottom sheet
class AddTransactionSheet extends StatefulWidget {
  final List<Account> accounts;
  final List<Map<String, dynamic>> gelirKategorileri;
  final List<Map<String, dynamic>> giderKategorileri;
  final String initialAccountId;
  final Future<void> Function(List<Islem> islemler, {List<DebtItem> splitDebts}) onSave;
  final void Function(
    BuildContext sheetContext,
    ImagePicker picker,
    void Function(String path) onSelected,
  ) onPickImage;

  const AddTransactionSheet({
    super.key,
    required this.accounts,
    required this.gelirKategorileri,
    required this.giderKategorileri,
    required this.initialAccountId,
    required this.onSave,
    required this.onPickImage,
  });

  @override
  State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  /// 0 gelir, 1 gider, 2 transfer
  int _tipIndex = 1;
  String? _kategori;
  int? _iconCode;
  bool _isRecurring = false;
  int _installments = 1;
  bool _splitEnabled = false;
  int _splitPeopleCount = 2;
  String? _imagePath;
  late String _accountId;
  String? _toAccountId;
  late String _currencyCode;
  DateTime _date = DateTime.now();
  final List<String> _selectedTags = [];

  final _tutarController = TextEditingController();
  final _aciklamaController = TextEditingController();
  final _customTagController = TextEditingController();
  final _splitNamesController = TextEditingController();
  final _imagePicker = ImagePicker();
  bool _saving = false;

  static const _quickAmounts = [50.0, 100.0, 250.0, 500.0, 1000.0];
  static const _installmentOptions = [1, 2, 3, 4, 6, 9, 12];
  static const _suggestedTags = ['tatil', 'ev', 'araba', 'is', 'hediye', 'acil'];

  @override
  void initState() {
    super.initState();
    _accountId = widget.initialAccountId;
    if (widget.accounts.length > 1) {
      _toAccountId = widget.accounts
          .firstWhere(
            (a) => a.id != _accountId,
            orElse: () => widget.accounts.last,
          )
          .id;
    } else if (widget.accounts.isNotEmpty) {
      _toAccountId = widget.accounts.first.id;
    }
    _currencyCode =
        ExchangeRateService.isConvertible(CurrencyManager().currencyCode)
            ? CurrencyManager().currencyCode
            : 'TRY';
  }

  @override
  void dispose() {
    _tutarController.dispose();
    _aciklamaController.dispose();
    _customTagController.dispose();
    _splitNamesController.dispose();
    super.dispose();
  }

  List<Account> get _accounts => widget.accounts;

  double? get _parsedAmount => double.tryParse(
        _tutarController.text.replaceAll(',', '.').replaceAll(RegExp(r'\s'), ''),
      );

  void _addQuickAmount(double amount) {
    final current = _parsedAmount ?? 0;
    final next = current + amount;
    setState(() {
      _tutarController.text =
          next % 1 == 0 ? next.toInt().toString() : next.toStringAsFixed(2);
    });
  }

  void _addCustomTag() {
    final cleaned = _customTagController.text
        .trim()
        .replaceAll('#', '')
        .replaceAll(' ', '')
        .toLowerCase();
    if (cleaned.isEmpty) return;
    if (!_selectedTags.contains(cleaned)) {
      setState(() => _selectedTags.add(cleaned));
    }
    _customTagController.clear();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      locale: const Locale('tr', 'TR'),
    );
    if (picked != null && mounted) {
      setState(() {
        _date = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _date.hour,
          _date.minute,
        );
      });
    }
  }

  Future<void> _save() async {
    final tutar = _parsedAmount;
    if (tutar == null || tutar <= 0) {
      _snack('Lütfen geçerli bir tutar girin', isError: true);
      return;
    }

    if (_tipIndex == 2) {
      if (_accounts.length < 2) {
        _snack('Transfer için en az 2 hesap gerekli', isError: true);
        return;
      }
      if (_toAccountId == null || _toAccountId == _accountId) {
        _snack('Farklı kaynak ve hedef hesap seçin', isError: true);
        return;
      }
      setState(() => _saving = true);
      final note = _aciklamaController.text.trim().isEmpty
          ? null
          : _aciklamaController.text.trim();
      final fromName = _accounts
          .firstWhere((a) => a.id == _accountId, orElse: () => _accounts.first)
          .name;
      final toName = _accounts
          .firstWhere((a) => a.id == _toAccountId, orElse: () => _accounts.first)
          .name;
      final pairNote = note ?? '$fromName → $toName';
      final transferId = 'tr_${DateTime.now().microsecondsSinceEpoch}';

      final out = Islem(
        id: '${transferId}_out',
        kategori: 'Transfer',
        tutar: tutar,
        tip: 'gider',
        tarih: _date,
        aciklama: pairNote,
        iconCode: Icons.swap_horiz.codePoint,
        accountId: _accountId,
        currencyCode: _currencyCode,
        transferId: transferId,
      );
      final inn = Islem(
        id: '${transferId}_in',
        kategori: 'Transfer',
        tutar: tutar,
        tip: 'gelir',
        tarih: _date,
        aciklama: pairNote,
        iconCode: Icons.swap_horiz.codePoint,
        accountId: _toAccountId!,
        currencyCode: _currencyCode,
        transferId: transferId,
      );
      try {
        await widget.onSave([out, inn]);
        if (mounted) Navigator.pop(context);
      } catch (e) {
        if (mounted) _snack('Hata: $e', isError: true);
      } finally {
        if (mounted) setState(() => _saving = false);
      }
      return;
    }

    if (_kategori == null || _iconCode == null) {
      _snack('Lütfen bir kategori seçin', isError: true);
      return;
    }

    setState(() => _saving = true);
    final tip = _tipIndex == 0 ? 'gelir' : 'gider';
    final note = _aciklamaController.text.trim().isEmpty
        ? null
        : _aciklamaController.text.trim();

    List<Islem> toSave;
    if (tip == 'gider' && _installments > 1) {
      toSave = FinanceCalculator.buildInstallmentTransactions(
        kategori: _kategori!,
        totalAmount: tutar,
        startDate: _date,
        installments: _installments,
        accountId: _accountId,
        currencyCode: _currencyCode,
        iconCode: _iconCode!,
        aciklama: note,
        imagePath: _imagePath,
        tags: List<String>.from(_selectedTags),
      );
    } else {
      toSave = [
        Islem(
          id: 'tx_${DateTime.now().microsecondsSinceEpoch}',
          kategori: _kategori!,
          tutar: tutar,
          tip: tip,
          tarih: _date,
          aciklama: note,
          iconCode: _iconCode,
          isRecurring: _isRecurring,
          imagePath: _imagePath,
          accountId: _accountId,
          currencyCode: _currencyCode,
          tags: List<String>.from(_selectedTags),
        ),
      ];
    }

    // Alman Usulü bölüşme -> Alacak kayıtları üret
    final List<DebtItem> splitDebts = [];
    if (tip == 'gider' && _splitEnabled && _splitPeopleCount >= 2) {
      final otherCount = _splitPeopleCount - 1;
      final perPerson = double.parse((tutar / _splitPeopleCount).toStringAsFixed(2));
      final rawNames = _splitNamesController.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final baseTs = DateTime.now().microsecondsSinceEpoch;
      final dueDate = _date.add(const Duration(days: 7));

      for (var i = 0; i < otherCount; i++) {
        final person = i < rawNames.length ? rawNames[i] : 'Arkadaş ${i + 1}';
        final label = note != null ? '$person ($note)' : '$person ($_kategori)';
        splitDebts.add(
          DebtItem(
            id: 'split_${baseTs}_$i',
            personName: label,
            amount: perPerson,
            type: 'Lent',
            dueDate: dueDate,
            isPaid: false,
            currencyCode: _currencyCode,
          ),
        );
      }
    }

    try {
      await widget.onSave(toSave, splitDebts: splitDebts);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) _snack('Hata: $e', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor:
            isError ? FinansAppColors.expenseRed : FinansAppColors.primary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.55);
    final border = theme.dividerColor;
    final tipColor = _tipIndex == 0
        ? FinansAppColors.incomeGreen
        : _tipIndex == 1
            ? FinansAppColors.expenseRed
            : theme.colorScheme.primary;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final currency = CurrencyManager();
    final currentAmt = _parsedAmount ?? 0;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.92,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: muted.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _tipIndex == 2 ? 'Hesaplar Arası Transfer' : 'Yeni İşlem',
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: theme.colorScheme.onSurface),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildTipSegment(theme, isDark),
                    const SizedBox(height: 18),
                    Text(
                      'Tutar',
                      style: theme.textTheme.labelMedium?.copyWith(color: muted),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _tutarController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.displayMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: tipColor,
                              fontFeatures: kTabularFigures,
                              letterSpacing: -1,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'[\d.,]')),
                            ],
                            decoration: InputDecoration(
                              hintText: '0',
                              hintStyle: theme.textTheme.displayMedium?.copyWith(
                                color: muted.withValues(alpha: 0.3),
                                fontWeight: FontWeight.w800,
                              ),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        if (_tutarController.text.isNotEmpty)
                          IconButton(
                            onPressed: () => setState(() => _tutarController.clear()),
                            icon: Icon(Icons.backspace_outlined, size: 20, color: muted),
                            tooltip: 'Tutarı temizle',
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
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
                          labelStyle: TextStyle(
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurface,
                            fontSize: 13,
                          ),
                          side: BorderSide(
                            color: selected ? theme.colorScheme.primary : border,
                          ),
                          backgroundColor: isDark
                              ? theme.colorScheme.surfaceContainerHighest
                              : FinansAppColors.backgroundGray,
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: _quickAmounts.map((a) {
                        return ActionChip(
                          label: Text('+${a.toInt()}'),
                          onPressed: () => _addQuickAmount(a),
                          backgroundColor: isDark
                              ? theme.colorScheme.surfaceContainerHighest
                              : FinansAppColors.backgroundGray,
                          side: BorderSide(color: border),
                          labelStyle: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontFeatures: kTabularFigures,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                    if (_tipIndex == 2) ...[
                      _sectionLabel('Kaynak Hesap', muted),
                      const SizedBox(height: 8),
                      _accountChips(
                        selectedId: _accountId,
                        onSelect: (id) {
                          setState(() {
                            _accountId = id;
                            if (_toAccountId == id && _accounts.length > 1) {
                              _toAccountId =
                                  _accounts.firstWhere((a) => a.id != id).id;
                            }
                          });
                        },
                        theme: theme,
                        border: border,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 14),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.arrow_downward_rounded,
                            size: 18,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _sectionLabel('Hedef Hesap', muted),
                      const SizedBox(height: 8),
                      _accountChips(
                        selectedId: _toAccountId,
                        onSelect: (id) => setState(() => _toAccountId = id),
                        theme: theme,
                        border: border,
                        isDark: isDark,
                        excludeId: _accountId,
                      ),
                    ] else ...[
                      _sectionLabel('Hesap', muted),
                      const SizedBox(height: 8),
                      _accountChips(
                        selectedId: _accountId,
                        onSelect: (id) => setState(() => _accountId = id),
                        theme: theme,
                        border: border,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 18),
                      _sectionLabel('Kategori', muted),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 174,
                        child: _CategoryGrid(
                          kategoriler: _tipIndex == 0
                              ? widget.gelirKategorileri
                              : widget.giderKategorileri,
                          secilenKategori: _kategori,
                          secilenIconCode: _iconCode,
                          tipRengi: tipColor,
                          onSelect: (k, c) => setState(() {
                            _kategori = k;
                            _iconCode = c;
                          }),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    _optionCard(
                      theme: theme,
                      border: border,
                      isDark: isDark,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.calendar_today_outlined, color: tipColor, size: 20),
                        title: Text(
                          DateFormat('d MMMM yyyy, EEEE', 'tr_TR').format(_date),
                          style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        trailing: TextButton(
                          onPressed: _pickDate,
                          child: const Text('Değiştir'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _aciklamaController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Açıklama (opsiyonel)',
                        prefixIcon: Icon(Icons.notes_rounded),
                      ),
                    ),
                    if (_tipIndex == 1) ...[
                      const SizedBox(height: 12),
                      // Taksitli Harcama
                      _optionCard(
                        theme: theme,
                        border: border,
                        isDark: isDark,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.credit_card_rounded, color: tipColor, size: 20),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Taksit Seçeneği',
                                      style: theme.textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  if (_installments > 1 && currentAmt > 0)
                                    Text(
                                      'Aylık ${currency.formatWithCode(currentAmt / _installments, _currencyCode, respectPrivacy: false)}',
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        color: tipColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: _installmentOptions.map((n) {
                                  final selected = _installments == n;
                                  return ChoiceChip(
                                    label: Text(n == 1 ? 'Tek Çekim' : '${n}x'),
                                    selected: selected,
                                    visualDensity: VisualDensity.compact,
                                    onSelected: (_) => setState(() {
                                      _installments = n;
                                      if (n > 1) _isRecurring = false;
                                    }),
                                    selectedColor: tipColor.withValues(alpha: 0.18),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Alman Usulü Bölüşme
                      _optionCard(
                        theme: theme,
                        border: border,
                        isDark: isDark,
                        child: Column(
                          children: [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              secondary: Icon(
                                Icons.groups_outlined,
                                color: _splitEnabled ? theme.colorScheme.primary : muted,
                              ),
                              title: Text(
                                'Alman Usulü Bölüş',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                              subtitle: Text(
                                'Diğer kişilerin payını Alacaklarım\'a ekle',
                                style: theme.textTheme.bodySmall?.copyWith(color: muted),
                              ),
                              value: _splitEnabled,
                              activeThumbColor: theme.colorScheme.primary,
                              onChanged: (v) => setState(() => _splitEnabled = v),
                            ),
                            if (_splitEnabled) ...[
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('Toplam Kişi: $_splitPeopleCount'),
                                        Row(
                                          children: [
                                            IconButton(
                                              onPressed: _splitPeopleCount > 2
                                                  ? () => setState(() => _splitPeopleCount--)
                                                  : null,
                                              icon: const Icon(Icons.remove_circle_outline),
                                            ),
                                            IconButton(
                                              onPressed: _splitPeopleCount < 12
                                                  ? () => setState(() => _splitPeopleCount++)
                                                  : null,
                                              icon: const Icon(Icons.add_circle_outline),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    if (currentAmt > 0)
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: 8),
                                        child: Text(
                                          'Kişi başı: ${currency.formatWithCode(currentAmt / _splitPeopleCount, _currencyCode, respectPrivacy: false)} (${_splitPeopleCount - 1} alacak kaydı oluşur)',
                                          style: theme.textTheme.labelMedium?.copyWith(
                                            color: FinansAppColors.incomeGreen,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    TextField(
                                      controller: _splitNamesController,
                                      decoration: const InputDecoration(
                                        labelText: 'Kişi adları (virgülle, opsiyonel)',
                                        hintText: 'Örn: Ali, Ayşe, Mehmet',
                                        isDense: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    if (_tipIndex != 2) ...[
                      const SizedBox(height: 10),
                      // Etiketler (#tag)
                      _optionCard(
                        theme: theme,
                        border: border,
                        isDark: isDark,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.tag_rounded, color: theme.colorScheme.primary, size: 20),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Etiketler (#)',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: {
                                  ..._suggestedTags,
                                  ..._selectedTags,
                                }.map((tag) {
                                  final selected = _selectedTags.contains(tag);
                                  return FilterChip(
                                    label: Text('#$tag'),
                                    selected: selected,
                                    visualDensity: VisualDensity.compact,
                                    onSelected: (v) => setState(() {
                                      if (v) {
                                        _selectedTags.add(tag);
                                      } else {
                                        _selectedTags.remove(tag);
                                      }
                                    }),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _customTagController,
                                      decoration: const InputDecoration(
                                        hintText: 'Özel etiket ekle (örn: yaztatili)',
                                        isDense: true,
                                      ),
                                      onSubmitted: (_) => _addCustomTag(),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton.filledTonal(
                                    onPressed: _addCustomTag,
                                    icon: const Icon(Icons.add_rounded),
                                    tooltip: 'Etiket Ekle',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _optionCard(
                        theme: theme,
                        border: border,
                        isDark: isDark,
                        child: Row(
                          children: [
                            Icon(
                              Icons.camera_alt_outlined,
                              color: _imagePath != null ? tipColor : muted,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _imagePath != null ? 'Fiş eklendi' : 'Fiş / Fotoğraf Ekle',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                            if (_imagePath != null)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: SafeReceiptImage(
                                  imagePath: _imagePath!,
                                  width: 40,
                                  height: 40,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            IconButton(
                              onPressed: () {
                                if (_imagePath != null) {
                                  setState(() => _imagePath = null);
                                } else {
                                  widget.onPickImage(context, _imagePicker, (path) {
                                    if (mounted) {
                                      setState(() => _imagePath = path);
                                    }
                                  });
                                }
                              },
                              icon: Icon(
                                _imagePath != null
                                    ? Icons.delete_outline
                                    : Icons.add_photo_alternate_outlined,
                                color: tipColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_installments == 1) ...[
                        const SizedBox(height: 10),
                        _optionCard(
                          theme: theme,
                          border: border,
                          isDark: isDark,
                          child: SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            secondary: Icon(
                              Icons.repeat_rounded,
                              color: _isRecurring ? tipColor : muted,
                            ),
                            title: Text(
                              'Her ay tekrarla (Abonelik / Sabit)',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            subtitle: Text(
                              'Bu işlem her ay otomatik eklensin',
                              style: theme.textTheme.bodySmall?.copyWith(color: muted),
                            ),
                            value: _isRecurring,
                            activeThumbColor: tipColor,
                            onChanged: (v) => setState(() => _isRecurring = v),
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: tipColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(
                            _tipIndex == 2
                                ? 'Transferi Kaydet'
                                : (_installments > 1
                                    ? '$_installments Taksit Olarak Kaydet'
                                    : 'İşlemi Kaydet'),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text, Color muted) {
    return Text(
      text,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: muted),
    );
  }

  Widget _buildTipSegment(ThemeData theme, bool isDark) {
    final items = [
      (0, 'Gelir', Icons.trending_up_rounded, FinansAppColors.incomeGreen),
      (1, 'Gider', Icons.trending_down_rounded, FinansAppColors.expenseRed),
      (2, 'Transfer', Icons.swap_horiz_rounded, theme.colorScheme.primary),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark
            ? theme.colorScheme.surfaceContainerHighest
            : FinansAppColors.backgroundGray,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: items.map((item) {
          final selected = _tipIndex == item.$1;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _tipIndex = item.$1;
                _kategori = null;
                _iconCode = null;
                if (_tipIndex != 1) {
                  _installments = 1;
                  _splitEnabled = false;
                }
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: selected ? item.$4 : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      item.$3,
                      size: 18,
                      color: selected
                          ? Colors.white
                          : theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      item.$2,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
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
        }).toList(),
      ),
    );
  }

  Widget _accountChips({
    required String? selectedId,
    required void Function(String id) onSelect,
    required ThemeData theme,
    required Color border,
    required bool isDark,
    String? excludeId,
  }) {
    final list = excludeId == null
        ? _accounts
        : _accounts.where((a) => a.id != excludeId).toList();
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final a = list[i];
          final selected = a.id == selectedId;
          return ChoiceChip(
            avatar: Icon(a.iconData, size: 16, color: a.color),
            label: Text(a.name),
            selected: selected,
            onSelected: (_) => onSelect(a.id),
            selectedColor: a.color.withValues(alpha: 0.18),
            side: BorderSide(color: selected ? a.color : border, width: selected ? 1.5 : 1),
            backgroundColor: isDark
                ? theme.colorScheme.surfaceContainerHighest
                : FinansAppColors.backgroundGray,
            labelStyle: TextStyle(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: theme.colorScheme.onSurface,
            ),
          );
        },
      ),
    );
  }

  Widget _optionCard({
    required ThemeData theme,
    required Color border,
    required bool isDark,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: isDark
            ? theme.colorScheme.surfaceContainerHighest
            : FinansAppColors.backgroundGray,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: child,
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  final List<Map<String, dynamic>> kategoriler;
  final String? secilenKategori;
  final int? secilenIconCode;
  final Color tipRengi;
  final void Function(String, int) onSelect;

  const _CategoryGrid({
    required this.kategoriler,
    required this.secilenKategori,
    required this.secilenIconCode,
    required this.tipRengi,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return GridView.builder(
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.88,
      ),
      itemCount: kategoriler.length,
      itemBuilder: (context, index) {
        final kategori = kategoriler[index];
        final adi = kategori['isim'] as String;
        final icon = kategori['ikon'] as IconData;
        final code = icon.codePoint;
        final secili = secilenKategori == adi && secilenIconCode == code;
        return Material(
          color: secili
              ? tipRengi.withValues(alpha: 0.14)
              : (isDark
                  ? theme.colorScheme.surfaceContainerHighest
                  : FinansAppColors.backgroundGray),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onSelect(adi, code),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: secili ? tipRengi : theme.dividerColor,
                  width: secili ? 2 : 1,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    color: secili
                        ? tipRengi
                        : theme.colorScheme.onSurface.withValues(alpha: 0.65),
                    size: 22,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    adi,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: secili ? FontWeight.w700 : FontWeight.w500,
                      color: secili
                          ? tipRengi
                          : theme.colorScheme.onSurface.withValues(alpha: 0.75),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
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
