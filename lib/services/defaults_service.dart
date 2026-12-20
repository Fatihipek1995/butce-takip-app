import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

/// Varsayılan hesap ve kategoriler için tek doğru kaynak (Single Source of Truth)
class DefaultsService {
  static List<Account> createDefaultAccounts() {
    return [
      Account(
        id: 'default_cash',
        name: 'Nakit',
        type: 'Cash',
        balance: 0.0,
        iconCode: Icons.account_balance_wallet.codePoint,
        colorValue: FinansAppColors.incomeGreen.toARGB32(),
      ),
      Account(
        id: 'credit_1',
        name: 'Kredi Kartı',
        type: 'CreditCard',
        balance: 0.0,
        iconCode: Icons.credit_card.codePoint,
        colorValue: FinansAppColors.expenseRed.toARGB32(),
      ),
      Account(
        id: 'bank_1',
        name: 'Banka Hesabı',
        type: 'Bank',
        balance: 0.0,
        iconCode: Icons.account_balance.codePoint,
        colorValue: FinansAppColors.primary.toARGB32(),
      ),
    ];
  }

  static List<CategoryItem> createDefaultCategories() {
    final gelir = <(String, IconData)>[
      ('Maaş', Icons.attach_money),
      ('Ek İş', Icons.work),
      ('Yatırım', Icons.trending_up),
      ('Hediye', Icons.card_giftcard),
      ('Kira Geliri', Icons.home),
      ('Diğer', Icons.add_circle),
    ];

    final gider = <(String, IconData)>[
      ('Gıda', Icons.restaurant),
      ('Ulaşım', Icons.directions_bus),
      ('Market', Icons.shopping_cart),
      ('Fatura', Icons.receipt),
      ('Sağlık', Icons.local_hospital),
      ('Eğlence', Icons.movie),
      ('Eğitim', Icons.school),
      ('Giyim', Icons.checkroom),
      ('Spor', Icons.sports_soccer),
      ('Seyahat', Icons.flight),
      ('Kira', Icons.home),
      ('Diğer', Icons.category),
    ];

    return [
      for (final item in gelir)
        CategoryItem(
          id: 'gelir_${item.$1.toLowerCase().replaceAll(' ', '_')}',
          name: item.$1,
          type: 'gelir',
          iconCode: item.$2.codePoint,
          colorValue: FinansAppColors.incomeGreen.toARGB32(),
        ),
      for (final item in gider)
        CategoryItem(
          id: 'gider_${item.$1.toLowerCase().replaceAll(' ', '_')}',
          name: item.$1,
          type: 'gider',
          iconCode: item.$2.codePoint,
          colorValue: FinansAppColors.primary.toARGB32(),
        ),
    ];
  }

  /// Hesap kutusu boşsa varsayılan hesapları oluşturur
  static Future<void> ensureDefaultAccounts(Box accountsBox) async {
    if (accountsBox.isEmpty) {
      for (final account in createDefaultAccounts()) {
        await accountsBox.put(account.id, account.toJson());
      }
    }
  }

  /// Kategori kutusu boşsa varsayılan kategorileri oluşturur
  static Future<void> ensureDefaultCategories(Box categoriesBox) async {
    if (categoriesBox.isEmpty) {
      for (final category in createDefaultCategories()) {
        await categoriesBox.put(category.id, category.toJson());
      }
    }
  }
}
