import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';

class AddCategoryDialog extends StatefulWidget {
  final String categoryType;
  final List<IconData> availableIcons;
  final List<CategoryItem> existingCategories;
  final CategoryItem? editing;
  final void Function(String name, int iconCode) onSave;

  const AddCategoryDialog({
    super.key,
    required this.categoryType,
    required this.availableIcons,
    required this.existingCategories,
    this.editing,
    required this.onSave,
  });

  @override
  State<AddCategoryDialog> createState() => _AddCategoryDialogState();
}

class _AddCategoryDialogState extends State<AddCategoryDialog> {
  late final TextEditingController _nameController;
  int? _selectedIconCode;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.editing?.name ?? '');
    _selectedIconCode = widget.editing?.iconCode ?? widget.availableIcons.first.codePoint;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _handleSave() {
    final categoryName = _nameController.text.trim();

    if (categoryName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lütfen kategori adı girin'),
          backgroundColor: FinansAppColors.expenseRed,
        ),
      );
      return;
    }

    if (_selectedIconCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lütfen bir ikon seçin'),
          backgroundColor: FinansAppColors.expenseRed,
        ),
      );
      return;
    }

    final duplicate = widget.existingCategories.any(
      (cat) =>
          cat.id != widget.editing?.id &&
          cat.name.toLowerCase() == categoryName.toLowerCase() &&
          cat.type == widget.categoryType,
    );

    if (duplicate) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bu kategori zaten mevcut'),
          backgroundColor: FinansAppColors.expenseRed,
        ),
      );
      return;
    }

    widget.onSave(categoryName, _selectedIconCode!);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEdit = widget.editing != null;

    return AlertDialog(
      title: Text(
        isEdit
            ? 'Kategoriyi Düzenle'
            : 'Yeni ${widget.categoryType == 'gelir' ? 'Gelir' : 'Gider'} Kategorisi',
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Kategori Adı',
                  hintText: 'Örn: Maaş, Gıda, Kahve',
                  prefixIcon: Icon(Icons.label_outline_rounded),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'İkon Seçin',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: GridView.builder(
                  shrinkWrap: true,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: widget.availableIcons.length,
                  itemBuilder: (context, index) {
                    final icon = widget.availableIcons[index];
                    final isSelected = _selectedIconCode == icon.codePoint;
                    return InkWell(
                      onTap: () => setState(() => _selectedIconCode = icon.codePoint),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isSelected
                              ? theme.colorScheme.primary.withValues(alpha: 0.16)
                              : theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? theme.colorScheme.primary
                                : theme.dividerColor,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: Icon(
                          icon,
                          color: isSelected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurface,
                          size: 24,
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
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        ElevatedButton(
          onPressed: _handleSave,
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

class CategoryPage extends StatefulWidget {
  const CategoryPage({super.key});

  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late Box _categoriesBox;
  List<CategoryItem> _categories = [];

  static const List<IconData> _availableIcons = [
    Icons.home,
    Icons.restaurant,
    Icons.local_cafe,
    Icons.shopping_cart,
    Icons.directions_bus,
    Icons.local_hospital,
    Icons.movie,
    Icons.school,
    Icons.checkroom,
    Icons.sports_soccer,
    Icons.flight,
    Icons.receipt,
    Icons.attach_money,
    Icons.work,
    Icons.trending_up,
    Icons.card_giftcard,
    Icons.category,
    Icons.fitness_center,
    Icons.car_rental,
    Icons.phone,
    Icons.wifi,
    Icons.electric_bolt,
    Icons.water_drop,
    Icons.local_gas_station,
    Icons.book,
    Icons.music_note,
    Icons.camera_alt,
    Icons.pets,
    Icons.child_care,
    Icons.subscriptions,
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _categoriesBox = Hive.box('categories');
    _loadCategories();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _loadCategories() {
    try {
      final loaded = _categoriesBox.values
          .map((item) => item is Map ? CategoryItem.fromJson(item) : null)
          .whereType<CategoryItem>()
          .toList();
      setState(() => _categories = loaded);
    } catch (e) {
      debugPrint('Kategori yükleme hatası: $e');
    }
  }

  List<CategoryItem> _byType(String type) =>
      _categories.where((c) => c.type == type).toList();

  Future<void> _deleteCategory(CategoryItem category) async {
    if (_byType(category.type).length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'En az bir ${category.type == 'gelir' ? 'gelir' : 'gider'} kategorisi olmalıdır',
          ),
          backgroundColor: FinansAppColors.expenseRed,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kategoriyi Sil'),
        content: Text('"${category.name}" kategorisini silmek istediğinize emin misiniz?'),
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
    await _categoriesBox.delete(category.id);
    _loadCategories();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${category.name} kategorisi silindi'),
          backgroundColor: FinansAppColors.primary,
        ),
      );
    }
  }

  void _showCategoryDialog({CategoryItem? editing}) {
    final categoryType =
        editing?.type ?? (_tabController.index == 0 ? 'gelir' : 'gider');

    showDialog(
      context: context,
      builder: (_) => AddCategoryDialog(
        categoryType: categoryType,
        availableIcons: _availableIcons,
        existingCategories: _categories,
        editing: editing,
        onSave: (name, iconCode) {
          final item = editing != null
              ? editing.copyWith(name: name, iconCode: iconCode)
              : CategoryItem(
                  id: '${categoryType}_${name.toLowerCase().replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}',
                  name: name,
                  type: categoryType,
                  iconCode: iconCode,
                  colorValue: FinansAppColors.primary.toARGB32(),
                );
          _categoriesBox.put(item.id, item.toJson());
          _loadCategories();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                editing == null
                    ? '${item.name} kategorisi eklendi'
                    : '${item.name} kategorisi güncellendi',
              ),
              backgroundColor: FinansAppColors.primary,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kategori Yönetimi'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: theme.colorScheme.primary,
          unselectedLabelColor: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          indicatorColor: theme.colorScheme.primary,
          tabs: [
            Tab(text: 'Gelir (${_byType('gelir').length})'),
            Tab(text: 'Gider (${_byType('gider').length})'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildList('gelir', theme),
          _buildList('gider', theme),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCategoryDialog(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Kategori Ekle', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _buildList(String type, ThemeData theme) {
    final list = _byType(type);
    if (list.isEmpty) {
      return const Center(child: Text('Henüz kategori yok'));
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final category = list[index];
        return Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: FinansAppColors.pastelForCategory(category.name),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                category.iconData,
                color: FinansAppColors.foregroundForCategory(category.name),
              ),
            ),
            title: Text(
              category.name,
              style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _showCategoryDialog(editing: category),
                  tooltip: 'Düzenle',
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: FinansAppColors.expenseRed),
                  onPressed: () => _deleteCategory(category),
                  tooltip: 'Sil',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
