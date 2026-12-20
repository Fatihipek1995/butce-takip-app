import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../models/models.dart';
import '../services/currency_service.dart';
import '../services/exchange_rate_service.dart';
import '../theme/app_theme.dart';

/// Altın, Döviz ve Yatırım Portföyü sayfası
class InvestmentsPage extends StatefulWidget {
  const InvestmentsPage({super.key});

  @override
  State<InvestmentsPage> createState() => _InvestmentsPageState();
}

class _InvestmentsPageState extends State<InvestmentsPage> {
  late Box _box;
  List<InvestmentAsset> _assets = [];

  @override
  void initState() {
    super.initState();
    _box = Hive.box('investments');
    _load();
  }

  void _load() {
    final loaded = _box.values
        .map((v) {
          try {
            return v is Map ? InvestmentAsset.fromJson(v) : null;
          } catch (_) {
            return null;
          }
        })
        .whereType<InvestmentAsset>()
        .toList();
    setState(() => _assets = loaded);
  }

  Future<void> _addOrEdit({InvestmentAsset? existing}) async {
    final result = await showDialog<InvestmentAsset>(
      context: context,
      builder: (_) => _InvestmentEditorDialog(existing: existing),
    );
    if (result == null || !mounted) return;
    await _box.put(result.id, result.toJson());
    _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(existing == null ? '${result.name} eklendi' : '${result.name} güncellendi'),
        backgroundColor: FinansAppColors.primary,
      ),
    );
  }

  Future<void> _delete(InvestmentAsset asset) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Varlığı Sil'),
        content: Text('"${asset.name}" yatırımını silmek istediğinize emin misiniz?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('İptal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil', style: TextStyle(color: FinansAppColors.expenseRed)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _box.delete(asset.id);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final rates = ExchangeRateService();
    final currency = CurrencyManager();

    final totalValueTry = _assets.fold(
      0.0,
      (s, a) => s + a.valueTry(liveUsdTry: rates.usdToTry, liveEurTry: rates.eurToTry),
    );
    final totalCostTry = _assets.fold(0.0, (s, a) => s + a.costTry);
    final profitTry = totalValueTry - totalCostTry;
    final profitPct = totalCostTry > 0 ? (profitTry / totalCostTry * 100) : 0.0;

    final displayTotal = rates.toDisplayCurrency(totalValueTry, 'TRY');
    final displayProfit = rates.toDisplayCurrency(profitTry, 'TRY');

    return Scaffold(
      appBar: AppBar(title: const Text('Altın & Yatırım Portföyü')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEdit(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Varlık Ekle', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const [Color(0xFF2B2412), Color(0xFF1A160B)]
                    : const [Color(0xFFD97706), Color(0xFFB45309)],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Toplam Portföy Değeri',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  currency.format(displayTotal),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    fontFeatures: kTabularFigures,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Toplam Kâr / Zarar',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${profitTry >= 0 ? '+' : ''}${currency.format(displayProfit)} (${profitTry >= 0 ? '+' : ''}%${profitPct.toStringAsFixed(1)})',
                        style: TextStyle(
                          color: profitTry >= 0
                              ? const Color(0xFFA7F3D0)
                              : const Color(0xFFFECACA),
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
          ),
          const SizedBox(height: 16),
          if (_assets.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: FinansAppColors.warningAmber.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.diamond_outlined,
                      size: 36,
                      color: FinansAppColors.warningAmber,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Henüz yatırım varlığı yok',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Gram altın, çeyrek, dolar veya euro birikimlerinizi ekleyerek anlık kâr/zarar durumunuzu takip edin.',
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            ..._assets.map((asset) => _buildAssetCard(asset, theme, rates, currency)),
        ],
      ),
    );
  }

  Widget _buildAssetCard(
    InvestmentAsset asset,
    ThemeData theme,
    ExchangeRateService rates,
    CurrencyManager currency,
  ) {
    final unitPriceTry = asset.effectiveUnitPriceTry(
      liveUsdTry: rates.usdToTry,
      liveEurTry: rates.eurToTry,
    );
    final valueTry = asset.quantity * unitPriceTry;
    final profitTry = valueTry - asset.costTry;
    final profitPct = asset.costTry > 0 ? (profitTry / asset.costTry * 100) : 0.0;
    final isLiveTcmb = (asset.assetType == 'USD' && rates.usdToTry != null) ||
        (asset.assetType == 'EUR' && rates.eurToTry != null);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _addOrEdit(existing: asset),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _colorForType(asset.assetType).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _iconForType(asset.assetType),
                  color: _colorForType(asset.assetType),
                ),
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
                            asset.name,
                            style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isLiveTcmb) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: FinansAppColors.incomeGreen.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'TCMB Canlı',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: FinansAppColors.incomeGreen,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_formatQty(asset.quantity)} ${_unitLabel(asset.assetType)} · Birim: ${currency.format(rates.toDisplayCurrency(unitPriceTry, 'TRY'))}',
                      style: theme.textTheme.bodySmall?.copyWith(fontFeatures: kTabularFigures),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    currency.format(rates.toDisplayCurrency(valueTry, 'TRY')),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: kTabularFigures,
                    ),
                  ),
                  Text(
                    '${profitTry >= 0 ? '+' : ''}%${profitPct.toStringAsFixed(1)}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: kTabularFigures,
                      color: profitTry >= 0
                          ? FinansAppColors.incomeGreen
                          : FinansAppColors.expenseRed,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, size: 20, color: FinansAppColors.expenseRed),
                onPressed: () => _delete(asset),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatQty(double q) => q % 1 == 0 ? q.toInt().toString() : q.toStringAsFixed(2);

  String _unitLabel(String type) {
    switch (type) {
      case 'GAU':
        return 'gr';
      case 'USD':
        return '\$';
      case 'EUR':
        return '€';
      default:
        return 'adet';
    }
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'USD':
        return Icons.attach_money_rounded;
      case 'EUR':
        return Icons.euro_rounded;
      case 'GAU':
      case 'QUARTER_GOLD':
      case 'FULL_GOLD':
        return Icons.diamond_rounded;
      default:
        return Icons.trending_up_rounded;
    }
  }

  Color _colorForType(String type) {
    switch (type) {
      case 'USD':
        return FinansAppColors.incomeGreen;
      case 'EUR':
        return FinansAppColors.primary;
      case 'GAU':
      case 'QUARTER_GOLD':
      case 'FULL_GOLD':
        return FinansAppColors.warningAmber;
      default:
        return const Color(0xFF8B5CF6);
    }
  }
}

class _InvestmentEditorDialog extends StatefulWidget {
  final InvestmentAsset? existing;
  const _InvestmentEditorDialog({this.existing});

  @override
  State<_InvestmentEditorDialog> createState() => _InvestmentEditorDialogState();
}

class _InvestmentEditorDialogState extends State<_InvestmentEditorDialog> {
  late String _assetType;
  late final TextEditingController _nameController;
  late final TextEditingController _qtyController;
  late final TextEditingController _buyPriceController;
  late final TextEditingController _currentPriceController;

  static const _types = [
    ('GAU', 'Gram Altın'),
    ('QUARTER_GOLD', 'Çeyrek Altın'),
    ('FULL_GOLD', 'Tam Altın'),
    ('USD', 'US Dolar'),
    ('EUR', 'Euro'),
    ('CUSTOM', 'Diğer'),
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final rates = ExchangeRateService();
    _assetType = e?.assetType ?? 'GAU';
    _nameController = TextEditingController(text: e?.name ?? 'Gram Altın');
    _qtyController = TextEditingController(
      text: e != null ? e.quantity.toString() : '',
    );
    _buyPriceController = TextEditingController(
      text: e != null ? e.buyPriceTry.toStringAsFixed(2) : '',
    );
    final initialCurrent = e?.currentPriceTry ??
        (_assetType == 'USD'
            ? (rates.usdToTry ?? 0)
            : _assetType == 'EUR'
                ? (rates.eurToTry ?? 0)
                : 0);
    _currentPriceController = TextEditingController(
      text: initialCurrent > 0 ? initialCurrent.toStringAsFixed(2) : '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _qtyController.dispose();
    _buyPriceController.dispose();
    _currentPriceController.dispose();
    super.dispose();
  }

  void _onTypeChanged(String type, String defaultName) {
    final rates = ExchangeRateService();
    setState(() {
      _assetType = type;
      if (widget.existing == null) {
        _nameController.text = defaultName;
      }
      if (type == 'USD' && rates.usdToTry != null) {
        _currentPriceController.text = rates.usdToTry!.toStringAsFixed(2);
      } else if (type == 'EUR' && rates.eurToTry != null) {
        _currentPriceController.text = rates.eurToTry!.toStringAsFixed(2);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEdit = widget.existing != null;
    final isTcmbAuto = _assetType == 'USD' || _assetType == 'EUR';

    return AlertDialog(
      title: Text(isEdit ? 'Varlığı Düzenle' : 'Yeni Yatırım Varlığı'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _types.map((t) {
                return ChoiceChip(
                  label: Text(t.$2),
                  selected: _assetType == t.$1,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => _onTypeChanged(t.$1, t.$2),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Varlık Adı'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _qtyController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))],
              decoration: InputDecoration(
                labelText: _assetType == 'GAU' ? 'Miktar (Gram)' : 'Miktar (Adet)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _buyPriceController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))],
              decoration: const InputDecoration(labelText: 'Alış Birim Fiyatı (₺)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _currentPriceController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))],
              decoration: InputDecoration(
                labelText: isTcmbAuto
                    ? 'Güncel Fiyat (₺ - TCMB otomatik günceller)'
                    : 'Güncel Birim Fiyatı (₺)',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
        ElevatedButton(
          onPressed: () {
            final name = _nameController.text.trim();
            final qty = double.tryParse(_qtyController.text.replaceAll(',', '.'));
            final buy = double.tryParse(_buyPriceController.text.replaceAll(',', '.')) ?? 0.0;
            final curr = double.tryParse(_currentPriceController.text.replaceAll(',', '.')) ?? buy;
            if (name.isEmpty || qty == null || qty <= 0) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Geçerli ad ve miktar girin'),
                  backgroundColor: FinansAppColors.expenseRed,
                ),
              );
              return;
            }
            final item = isEdit
                ? widget.existing!.copyWith(
                    name: name,
                    assetType: _assetType,
                    quantity: qty,
                    buyPriceTry: buy,
                    currentPriceTry: curr,
                    updatedAt: DateTime.now(),
                  )
                : InvestmentAsset(
                    id: 'inv_${DateTime.now().microsecondsSinceEpoch}',
                    name: name,
                    assetType: _assetType,
                    quantity: qty,
                    buyPriceTry: buy,
                    currentPriceTry: curr,
                  );
            Navigator.pop(context, item);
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
