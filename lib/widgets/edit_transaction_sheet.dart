import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../services/currency_service.dart';
import '../services/exchange_rate_service.dart';
import '../theme/app_theme.dart';
import 'receipt_image.dart';

class EditTransactionSheet extends StatefulWidget {
  final Islem islem;
  final List<Account> accounts;
  final List<Map<String, dynamic>> gelirKategorileri;
  final List<Map<String, dynamic>> giderKategorileri;
  final Future<void> Function(Islem updated) onSave;
  final void Function(
    BuildContext sheetContext,
    ImagePicker picker,
    void Function(String path) onSelected,
  ) onPickImage;

  const EditTransactionSheet({
    super.key,
    required this.islem,
    required this.accounts,
    required this.gelirKategorileri,
    required this.giderKategorileri,
    required this.onSave,
    required this.onPickImage,
  });

  @override
  State<EditTransactionSheet> createState() => _EditTransactionSheetState();
}

class _EditTransactionSheetState extends State<EditTransactionSheet> {
  late int _tipIndex;
  late String? _kategori;
  late int? _iconCode;
  late bool _isRecurring;
  late String? _imagePath;
  late String _accountId;
  late String _currencyCode;
  late DateTime _date;
  late List<String> _selectedTags;
  late final TextEditingController _tutarController;
  late final TextEditingController _aciklamaController;
  final _customTagController = TextEditingController();
  final _imagePicker = ImagePicker();
  bool _saving = false;

  static const _suggestedTags = ['tatil', 'ev', 'araba', 'is', 'hediye', 'acil'];

  @override
  void initState() {
    super.initState();
    final i = widget.islem;
    _tipIndex = i.tip == 'gelir' ? 0 : 1;
    _kategori = i.kategori;
    _iconCode = i.iconCode;
    _isRecurring = i.isRecurring;
    _imagePath = i.imagePath;
    _accountId = i.accountId.isNotEmpty
        ? i.accountId
        : (widget.accounts.isNotEmpty ? widget.accounts.first.id : 'default_cash');
    _currencyCode =
        ExchangeRateService.isConvertible(i.currencyCode) ? i.currencyCode : 'TRY';
    _date = i.tarih;
    _selectedTags = List<String>.from(i.tags);
    _tutarController = TextEditingController(
      text: i.tutar % 1 == 0 ? i.tutar.toInt().toString() : i.tutar.toStringAsFixed(2),
    );
    _aciklamaController = TextEditingController(text: i.aciklama ?? '');
  }

  @override
  void dispose() {
    _tutarController.dispose();
    _aciklamaController.dispose();
    _customTagController.dispose();
    super.dispose();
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
    final tutar = double.tryParse(
      _tutarController.text.replaceAll(',', '.').replaceAll(RegExp(r'\s'), ''),
    );
    if (tutar == null || tutar <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lütfen geçerli bir tutar girin'),
          backgroundColor: FinansAppColors.expenseRed,
        ),
      );
      return;
    }
    if (_kategori == null || _iconCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lütfen bir kategori seçin'),
          backgroundColor: FinansAppColors.expenseRed,
        ),
      );
      return;
    }
    setState(() => _saving = true);

    final updated = widget.islem.copyWith(
      kategori: _kategori!,
      tutar: tutar,
      tip: _tipIndex == 0 ? 'gelir' : 'gider',
      tarih: _date,
      aciklama: _aciklamaController.text.trim().isEmpty
          ? ''
          : _aciklamaController.text.trim(),
      iconCode: _iconCode,
      isRecurring: _isRecurring,
      imagePath: _imagePath,
      clearImagePath: _imagePath == null,
      accountId: _accountId,
      currencyCode: _currencyCode,
      tags: List<String>.from(_selectedTags),
    );

    try {
      await widget.onSave(updated);
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.55);
    final border = theme.dividerColor;
    final tipColor =
        _tipIndex == 0 ? FinansAppColors.incomeGreen : FinansAppColors.expenseRed;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.9,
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
                      'İşlemi Düzenle',
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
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
                          _tipTab(0, 'Gelir', Icons.trending_up_rounded, FinansAppColors.incomeGreen),
                          _tipTab(1, 'Gider', Icons.trending_down_rounded, FinansAppColors.expenseRed),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _tutarController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.displayMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: tipColor,
                        fontFeatures: kTabularFigures,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d.,]')),
                      ],
                      decoration: const InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: '0',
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
                          side: BorderSide(
                            color: selected ? theme.colorScheme.primary : border,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: widget.accounts.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, i) {
                          final a = widget.accounts[i];
                          final selected = a.id == _accountId;
                          return ChoiceChip(
                            avatar: Icon(a.iconData, size: 16, color: a.color),
                            label: Text(a.name),
                            selected: selected,
                            onSelected: (_) => setState(() => _accountId = a.id),
                            selectedColor: a.color.withValues(alpha: 0.18),
                            side: BorderSide(color: selected ? a.color : border),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 174,
                      child: GridView.builder(
                        padding: EdgeInsets.zero,
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 0.88,
                        ),
                        itemCount: (_tipIndex == 0
                                ? widget.gelirKategorileri
                                : widget.giderKategorileri)
                            .length,
                        itemBuilder: (context, index) {
                          final list = _tipIndex == 0
                              ? widget.gelirKategorileri
                              : widget.giderKategorileri;
                          final kat = list[index];
                          final adi = kat['isim'] as String;
                          final icon = kat['ikon'] as IconData;
                          final code = icon.codePoint;
                          final secili = _kategori == adi && _iconCode == code;
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(() {
                              _kategori = adi;
                              _iconCode = code;
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                color: secili
                                    ? tipColor.withValues(alpha: 0.14)
                                    : (isDark
                                        ? theme.colorScheme.surfaceContainerHighest
                                        : FinansAppColors.backgroundGray),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: secili ? tipColor : border,
                                  width: secili ? 2 : 1,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(icon, color: secili ? tipColor : muted, size: 22),
                                  const SizedBox(height: 6),
                                  Text(
                                    adi,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: secili ? FontWeight.w700 : FontWeight.w500,
                                      color: secili ? tipColor : muted,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.calendar_today_outlined, color: tipColor),
                      title: Text(DateFormat('d MMMM yyyy', 'tr_TR').format(_date)),
                      trailing: TextButton(onPressed: _pickDate, child: const Text('Değiştir')),
                    ),
                    TextField(
                      controller: _aciklamaController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Açıklama',
                        prefixIcon: Icon(Icons.notes_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text('Etiketler (#)', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: {..._suggestedTags, ..._selectedTags}.map((tag) {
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
                              hintText: 'Yeni etiket ekle',
                              isDense: true,
                            ),
                            onSubmitted: (_) => _addCustomTag(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          onPressed: _addCustomTag,
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(Icons.repeat_rounded, color: _isRecurring ? tipColor : muted),
                      title: const Text('Her ay tekrarla'),
                      value: _isRecurring,
                      activeThumbColor: tipColor,
                      onChanged: (v) => setState(() => _isRecurring = v),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.camera_alt_outlined,
                        color: _imagePath != null ? tipColor : muted,
                      ),
                      title: Text(_imagePath != null ? 'Fiş eklendi' : 'Fiş / Fotoğraf'),
                      trailing: IconButton(
                        icon: Icon(
                          _imagePath != null
                              ? Icons.delete_outline
                              : Icons.add_photo_alternate_outlined,
                        ),
                        onPressed: () {
                          if (_imagePath != null) {
                            setState(() => _imagePath = null);
                          } else {
                            widget.onPickImage(context, _imagePicker, (p) {
                              if (mounted) setState(() => _imagePath = p);
                            });
                          }
                        },
                      ),
                      subtitle: _imagePath != null
                          ? Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: SafeReceiptImage(
                                imagePath: _imagePath!,
                                height: 72,
                                borderRadius: BorderRadius.circular(10),
                              ),
                            )
                          : null,
                    ),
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
                        : const Text(
                            'Değişiklikleri Kaydet',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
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

  Widget _tipTab(int index, String label, IconData icon, Color color) {
    final selected = _tipIndex == index;
    final theme = Theme.of(context);
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          _tipIndex = index;
          if ((_tipIndex == 0 &&
                  widget.gelirKategorileri.every((k) => k['isim'] != _kategori)) ||
              (_tipIndex == 1 &&
                  widget.giderKategorileri.every((k) => k['isim'] != _kategori))) {
            _kategori = null;
            _iconCode = null;
          }
        }),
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
