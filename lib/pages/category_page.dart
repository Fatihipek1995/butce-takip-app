import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../main.dart';

// Add Category Dialog Widget
class AddCategoryDialog extends StatefulWidget {
  final String categoryType;
  final List<IconData> availableIcons;
  final List<CategoryItem> existingCategories;
  final Function(String, int) onSave;

  const AddCategoryDialog({
    super.key,
    required this.categoryType,
    required this.availableIcons,
    required this.existingCategories,
    required this.onSave,
  });

  @override
  State<AddCategoryDialog> createState() => _AddCategoryDialogState();
}

class _AddCategoryDialogState extends State<AddCategoryDialog> {
  final TextEditingController _nameController = TextEditingController();
  int? _selectedIconCode;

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
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    
    if (_selectedIconCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lütfen bir ikon seçin'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Check if category name already exists for this type
    final existingCategory = widget.existingCategories.firstWhere(
      (cat) => cat.name.toLowerCase() == categoryName.toLowerCase() && cat.type == widget.categoryType,
      orElse: () => CategoryItem(id: '', name: '', type: ''),
    );

    if (existingCategory.id.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bu kategori zaten mevcut'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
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
    
    return AlertDialog(
      title: Text(
        'Yeni ${widget.categoryType == 'gelir' ? 'Gelir' : 'Gider'} Kategorisi',
        style: theme.textTheme.titleLarge,
      ),
      contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            // Category Name Input
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Kategori Adı',
                hintText: 'Örn: Maaş, Gıda',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.label),
              ),
            ),
            const SizedBox(height: 20),
            // Icon Picker
            Text(
              'İkon Seçin',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const ClampingScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 1.0,
                ),
                itemCount: widget.availableIcons.length,
                itemBuilder: (context, index) {
                  final icon = widget.availableIcons[index];
                  final isSelected = _selectedIconCode == icon.codePoint;
                  return InkWell(
                    onTap: () {
                      setState(() {
                        _selectedIconCode = icon.codePoint;
                      });
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? FinansAppColors.primaryIndigo.withOpacity(0.2)
                            : theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? FinansAppColors.primaryIndigo
                              : Colors.grey[300]!,
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: Icon(
                        icon,
                        color: isSelected
                            ? FinansAppColors.primaryIndigo
                            : theme.colorScheme.onSurface,
                        size: 28,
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
      actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        ElevatedButton(
          onPressed: _handleSave,
          style: ElevatedButton.styleFrom(
            backgroundColor: FinansAppColors.primaryIndigo,
            foregroundColor: Colors.white,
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

class _CategoryPageState extends State<CategoryPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late Box _categoriesBox;
  List<CategoryItem> _categories = [];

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
      final categoriesList = _categoriesBox.values.toList();
      setState(() {
        _categories = categoriesList
            .map((item) {
              final categoryMap = item is Map ? Map<String, dynamic>.from(item) : item as Map<String, dynamic>;
              return CategoryItem.fromJson(categoryMap);
            })
            .toList();
      });
    } catch (e) {
      debugPrint('Kategori yükleme hatası: $e');
    }
  }

  List<CategoryItem> _getCategoriesByType(String type) {
    return _categories.where((cat) => cat.type == type).toList();
  }

  void _deleteCategory(CategoryItem category) {
    final typeCategories = _getCategoriesByType(category.type);
    
    // Prevent deleting if it's the last category
    if (typeCategories.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('En az bir ${category.type == 'gelir' ? 'gelir' : 'gider'} kategorisi olmalıdır'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    // Show confirmation dialog
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kategoriyi Sil'),
        content: Text('${category.name} kategorisini silmek istediğinize emin misiniz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () {
              _categoriesBox.delete(category.id);
              _loadCategories();
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${category.name} kategorisi silindi'),
                  backgroundColor: FinansAppColors.primaryIndigo,
                  behavior: SnackBarBehavior.floating,
                  duration: const Duration(seconds: 2),
                ),
              );
            },
            child: const Text('Sil', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showAddCategoryDialog() {
    final String categoryType = _tabController.index == 0 ? 'gelir' : 'gider';
    
    // Common Material Icons for selection
    final List<IconData> availableIcons = [
      Icons.home,
      Icons.restaurant,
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
    ];

    showDialog(
      context: context,
      builder: (context) => AddCategoryDialog(
        categoryType: categoryType,
        availableIcons: availableIcons,
        existingCategories: _categories,
        onSave: (categoryName, selectedIconCode) {
          // Create and save new category
          final newCategory = CategoryItem(
            id: '${categoryType}_${categoryName.trim().toLowerCase().replaceAll(' ', '_')}',
            name: categoryName.trim(),
            type: categoryType,
            iconCode: selectedIconCode,
            colorValue: FinansAppColors.primaryIndigo.value,
          );

          _categoriesBox.put(newCategory.id, newCategory.toJson());
          _loadCategories();
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${newCategory.name} kategorisi eklendi'),
              backgroundColor: FinansAppColors.primaryIndigo,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentType = _tabController.index == 0 ? 'gelir' : 'gider';
    final currentCategories = _getCategoriesByType(currentType);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Kategori Yönetimi',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface,
          ),
        ),
        centerTitle: true,
        backgroundColor: theme.colorScheme.surface,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: FinansAppColors.primaryIndigo,
          unselectedLabelColor: theme.colorScheme.onSurface.withOpacity(0.6),
          indicatorColor: FinansAppColors.primaryIndigo,
          tabs: const [
            Tab(text: 'Gelir'),
            Tab(text: 'Gider'),
          ],
          onTap: (index) {
            setState(() {});
          },
        ),
      ),
      body: currentCategories.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.category_outlined,
                    size: 80,
                    color: theme.colorScheme.onSurface.withOpacity(0.3),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Henüz kategori yok',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Yeni kategori eklemek için + butonuna basın',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withOpacity(0.6),
                    ),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: currentCategories.length,
              itemBuilder: (context, index) {
                final category = currentCategories[index];
                return Dismissible(
                  key: Key(category.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.delete,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  onDismissed: (direction) {
                    _deleteCategory(category);
                  },
                  child: Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: Colors.grey[200]!,
                        width: 1,
                      ),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      leading: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: FinansAppColors.primaryIndigo.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          category.iconData,
                          color: FinansAppColors.primaryIndigo,
                          size: 24,
                        ),
                      ),
                      title: Text(
                        category.name,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () => _deleteCategory(category),
                        tooltip: 'Sil',
                      ),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddCategoryDialog,
        backgroundColor: FinansAppColors.primaryIndigo,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}
