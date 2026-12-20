import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Release derlemede ikon tree-shaking'i destekleyen sabit IconData eşleyici
class AppIconRegistry {
  static final Map<int, IconData> _byCodePoint = {
    for (final icon in _allIcons) icon.codePoint: icon,
  };

  static const List<IconData> _allIcons = [
    Icons.account_balance_wallet,
    Icons.credit_card,
    Icons.account_balance,
    Icons.savings,
    Icons.swap_horiz,
    Icons.trending_up,
    Icons.trending_down,
    Icons.add_circle,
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

  static IconData fromCodePoint(int codePoint, {IconData fallback = Icons.category}) {
    return _byCodePoint[codePoint] ?? fallback;
  }
}

/// Hesap modeli (Hive 'accounts' kutusunda saklanır)
class Account {
  final String id;
  final String name;
  final String type; // 'Cash', 'Bank', 'CreditCard'
  final double balance; // Her zaman TRY karşılığı saklanır
  final int iconCode;
  final int colorValue;
  /// Kredi kartı hesap kesim günü (1-28)
  final int? statementDay;
  /// Kredi kartı son ödeme günü (1-28)
  final int? dueDay;

  Account({
    required this.id,
    required this.name,
    required this.type,
    this.balance = 0.0,
    int? iconCode,
    int? colorValue,
    this.statementDay,
    this.dueDay,
  })  : iconCode = iconCode ?? Icons.account_balance_wallet.codePoint,
        colorValue = colorValue ?? FinansAppColors.incomeGreen.toARGB32();

  IconData get iconData => AppIconRegistry.fromCodePoint(
        iconCode,
        fallback: Icons.account_balance_wallet,
      );
  Color get color => Color(colorValue);

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'balance': balance,
      'iconCode': iconCode,
      'colorValue': colorValue,
      if (statementDay != null) 'statementDay': statementDay,
      if (dueDay != null) 'dueDay': dueDay,
    };
  }

  factory Account.fromJson(Map<dynamic, dynamic> json) {
    final safeJson = Map<String, dynamic>.from(json);
    return Account(
      id: safeJson['id'] as String,
      name: safeJson['name'] as String,
      type: safeJson['type'] as String? ?? 'Cash',
      balance: (safeJson['balance'] as num?)?.toDouble() ?? 0.0,
      iconCode: safeJson['iconCode'] as int? ?? Icons.account_balance_wallet.codePoint,
      colorValue: safeJson['colorValue'] as int? ?? FinansAppColors.incomeGreen.toARGB32(),
      statementDay: safeJson['statementDay'] as int?,
      dueDay: safeJson['dueDay'] as int?,
    );
  }

  Account copyWith({
    String? id,
    String? name,
    String? type,
    double? balance,
    int? iconCode,
    int? colorValue,
    int? statementDay,
    bool clearStatementDay = false,
    int? dueDay,
    bool clearDueDay = false,
  }) {
    return Account(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      balance: balance ?? this.balance,
      iconCode: iconCode ?? this.iconCode,
      colorValue: colorValue ?? this.colorValue,
      statementDay: clearStatementDay ? null : (statementDay ?? this.statementDay),
      dueDay: clearDueDay ? null : (dueDay ?? this.dueDay),
    );
  }
}

/// Birikim hedefi modeli (Hive 'savings' kutusunda saklanır)
class SavingsGoal {
  final String id;
  final String name;
  final double targetAmount;
  final double currentAmount;
  final DateTime deadline;
  final int iconCode;
  final int colorValue;
  final String currencyCode;

  SavingsGoal({
    required this.id,
    required this.name,
    required this.targetAmount,
    this.currentAmount = 0.0,
    required this.deadline,
    int? iconCode,
    int? colorValue,
    this.currencyCode = 'TRY',
  })  : iconCode = iconCode ?? Icons.savings.codePoint,
        colorValue = colorValue ?? FinansAppColors.primary.toARGB32();

  IconData get iconData => AppIconRegistry.fromCodePoint(
        iconCode,
        fallback: Icons.account_balance_wallet,
      );
  Color get color => Color(colorValue);
  bool get isCompleted => targetAmount > 0 && currentAmount >= targetAmount;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'targetAmount': targetAmount,
      'currentAmount': currentAmount,
      'deadline': deadline.toIso8601String(),
      'iconCode': iconCode,
      'colorValue': colorValue,
      'currencyCode': currencyCode,
    };
  }

  factory SavingsGoal.fromJson(Map<dynamic, dynamic> json) {
    final safeJson = Map<String, dynamic>.from(json);
    return SavingsGoal(
      id: safeJson['id'] as String,
      name: safeJson['name'] as String,
      targetAmount: (safeJson['targetAmount'] as num).toDouble(),
      currentAmount: (safeJson['currentAmount'] as num?)?.toDouble() ?? 0.0,
      deadline: DateTime.parse(safeJson['deadline'] as String),
      iconCode: safeJson['iconCode'] as int? ?? Icons.savings.codePoint,
      colorValue: safeJson['colorValue'] as int? ?? FinansAppColors.primary.toARGB32(),
      currencyCode: safeJson['currencyCode'] as String? ?? 'TRY',
    );
  }

  SavingsGoal copyWith({
    String? id,
    String? name,
    double? targetAmount,
    double? currentAmount,
    DateTime? deadline,
    int? iconCode,
    int? colorValue,
    String? currencyCode,
  }) {
    return SavingsGoal(
      id: id ?? this.id,
      name: name ?? this.name,
      targetAmount: targetAmount ?? this.targetAmount,
      currentAmount: currentAmount ?? this.currentAmount,
      deadline: deadline ?? this.deadline,
      iconCode: iconCode ?? this.iconCode,
      colorValue: colorValue ?? this.colorValue,
      currencyCode: currencyCode ?? this.currencyCode,
    );
  }
}

/// Kategori modeli (Hive 'categories' kutusunda saklanır)
class CategoryItem {
  final String id;
  final String name;
  final String type; // 'gelir' veya 'gider'
  final int iconCode;
  final int colorValue;

  CategoryItem({
    required this.id,
    required this.name,
    required this.type,
    int? iconCode,
    int? colorValue,
  })  : iconCode = iconCode ?? Icons.category.codePoint,
        colorValue = colorValue ?? FinansAppColors.primary.toARGB32();

  IconData get iconData => AppIconRegistry.fromCodePoint(
        iconCode,
        fallback: Icons.account_balance_wallet,
      );
  Color get color => Color(colorValue);

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'iconCode': iconCode,
      'colorValue': colorValue,
    };
  }

  factory CategoryItem.fromJson(Map<dynamic, dynamic> json) {
    final safeJson = Map<String, dynamic>.from(json);
    return CategoryItem(
      id: safeJson['id'] as String,
      name: safeJson['name'] as String,
      type: safeJson['type'] as String,
      iconCode: safeJson['iconCode'] as int? ?? Icons.category.codePoint,
      colorValue: safeJson['colorValue'] as int? ?? FinansAppColors.primary.toARGB32(),
    );
  }

  CategoryItem copyWith({
    String? id,
    String? name,
    String? type,
    int? iconCode,
    int? colorValue,
  }) {
    return CategoryItem(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      iconCode: iconCode ?? this.iconCode,
      colorValue: colorValue ?? this.colorValue,
    );
  }
}

/// İşlem modeli (mevcut Play Store verileriyle %100 geriye uyumlu)
class Islem {
  final String id;
  final String kategori;
  final double tutar;
  final String tip; // 'gelir' veya 'gider'
  final DateTime tarih;
  final String? aciklama;
  final int iconCode;
  final bool isRecurring;
  final String? imagePath;
  final String accountId;
  /// İşlemin para birimi: TRY, USD, EUR
  final String currencyCode;
  /// Transfer çiftlerini birbirine bağlayan ortak ID
  final String? transferId;
  /// Otomatik üretilen tekrarlayan işlemin kaynak şablon ID'si
  final String? recurringSourceId;
  /// Etiketler (#tatil, #araba vb.)
  final List<String> tags;
  /// Taksitli harcama bilgileri
  final String? installmentGroupId;
  final int? installmentIndex;
  final int? installmentTotal;

  Islem({
    String? id,
    required this.kategori,
    required this.tutar,
    required this.tip,
    required this.tarih,
    this.aciklama,
    int? iconCode,
    this.isRecurring = false,
    this.imagePath,
    required this.accountId,
    this.currencyCode = 'TRY',
    this.transferId,
    this.recurringSourceId,
    this.tags = const [],
    this.installmentGroupId,
    this.installmentIndex,
    this.installmentTotal,
  })  : id = id ?? '${tarih.microsecondsSinceEpoch}_${kategori.hashCode}_${tutar.hashCode}',
        iconCode = iconCode ?? Icons.category.codePoint;

  bool get isTransfer => kategori == 'Transfer' || transferId != null;
  bool get isInstallment =>
      installmentTotal != null && installmentTotal! > 1 && installmentIndex != null;

  IconData get iconData => AppIconRegistry.fromCodePoint(
        iconCode,
        fallback: Icons.account_balance_wallet,
      );

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'kategori': kategori,
      'tutar': tutar,
      'tip': tip,
      'tarih': tarih.toIso8601String(),
      'aciklama': aciklama,
      'iconCode': iconCode,
      'isRecurring': isRecurring,
      'imagePath': imagePath,
      'accountId': accountId,
      'currencyCode': currencyCode,
      if (transferId != null) 'transferId': transferId,
      if (recurringSourceId != null) 'recurringSourceId': recurringSourceId,
      if (tags.isNotEmpty) 'tags': tags,
      if (installmentGroupId != null) 'installmentGroupId': installmentGroupId,
      if (installmentIndex != null) 'installmentIndex': installmentIndex,
      if (installmentTotal != null) 'installmentTotal': installmentTotal,
    };
  }

  factory Islem.fromJson(Map<dynamic, dynamic> json) {
    final safeJson = Map<String, dynamic>.from(json);
    final tarih = DateTime.parse(safeJson['tarih'] as String);
    final kategori = safeJson['kategori'] as String;
    final tutar = (safeJson['tutar'] as num).toDouble();
    final rawTags = safeJson['tags'];
    final parsedTags = rawTags is List
        ? rawTags.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const <String>[];

    return Islem(
      id: safeJson['id'] as String?,
      kategori: kategori,
      tutar: tutar,
      tip: safeJson['tip'] as String,
      tarih: tarih,
      aciklama: safeJson['aciklama'] as String?,
      iconCode: safeJson['iconCode'] as int? ?? Icons.category.codePoint,
      isRecurring: safeJson['isRecurring'] as bool? ?? false,
      imagePath: safeJson['imagePath'] as String?,
      accountId: safeJson['accountId'] as String? ?? '',
      currencyCode: safeJson['currencyCode'] as String? ?? 'TRY',
      transferId: safeJson['transferId'] as String?,
      recurringSourceId: safeJson['recurringSourceId'] as String?,
      tags: parsedTags,
      installmentGroupId: safeJson['installmentGroupId'] as String?,
      installmentIndex: safeJson['installmentIndex'] as int?,
      installmentTotal: safeJson['installmentTotal'] as int?,
    );
  }

  Islem copyWith({
    String? id,
    String? kategori,
    double? tutar,
    String? tip,
    DateTime? tarih,
    String? aciklama,
    int? iconCode,
    bool? isRecurring,
    String? imagePath,
    bool clearImagePath = false,
    String? accountId,
    String? currencyCode,
    String? transferId,
    String? recurringSourceId,
    List<String>? tags,
    String? installmentGroupId,
    int? installmentIndex,
    int? installmentTotal,
  }) {
    return Islem(
      id: id ?? this.id,
      kategori: kategori ?? this.kategori,
      tutar: tutar ?? this.tutar,
      tip: tip ?? this.tip,
      tarih: tarih ?? this.tarih,
      aciklama: aciklama ?? this.aciklama,
      iconCode: iconCode ?? this.iconCode,
      isRecurring: isRecurring ?? this.isRecurring,
      imagePath: clearImagePath ? null : (imagePath ?? this.imagePath),
      accountId: accountId ?? this.accountId,
      currencyCode: currencyCode ?? this.currencyCode,
      transferId: transferId ?? this.transferId,
      recurringSourceId: recurringSourceId ?? this.recurringSourceId,
      tags: tags ?? this.tags,
      installmentGroupId: installmentGroupId ?? this.installmentGroupId,
      installmentIndex: installmentIndex ?? this.installmentIndex,
      installmentTotal: installmentTotal ?? this.installmentTotal,
    );
  }
}

/// Borç / Alacak modeli (Hive 'debts' kutusunda saklanır)
class DebtItem {
  final String id;
  final String personName;
  final double amount;
  final String type; // 'Lent' veya 'Borrowed'
  final DateTime dueDate;
  final bool isPaid;
  final String currencyCode;

  DebtItem({
    required this.id,
    required this.personName,
    required this.amount,
    required this.type,
    required this.dueDate,
    this.isPaid = false,
    this.currencyCode = 'TRY',
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'personName': personName,
      'amount': amount,
      'type': type,
      'dueDate': dueDate.toIso8601String(),
      'isPaid': isPaid,
      'currencyCode': currencyCode,
    };
  }

  factory DebtItem.fromJson(Map<dynamic, dynamic> json) {
    final safeJson = Map<String, dynamic>.from(json);
    return DebtItem(
      id: safeJson['id'] as String,
      personName: safeJson['personName'] as String,
      amount: (safeJson['amount'] as num).toDouble(),
      type: safeJson['type'] as String,
      dueDate: DateTime.parse(safeJson['dueDate'] as String),
      isPaid: safeJson['isPaid'] as bool? ?? false,
      currencyCode: safeJson['currencyCode'] as String? ?? 'TRY',
    );
  }

  DebtItem copyWith({
    String? id,
    String? personName,
    double? amount,
    String? type,
    DateTime? dueDate,
    bool? isPaid,
    String? currencyCode,
  }) {
    return DebtItem(
      id: id ?? this.id,
      personName: personName ?? this.personName,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      dueDate: dueDate ?? this.dueDate,
      isPaid: isPaid ?? this.isPaid,
      currencyCode: currencyCode ?? this.currencyCode,
    );
  }
}

/// Altın & Yatırım portföy varlığı (Hive 'investments' kutusunda saklanır)
class InvestmentAsset {
  final String id;
  final String name;
  /// 'USD', 'EUR', 'GAU' (Gram Altın), 'QUARTER_GOLD' (Çeyrek), 'FULL_GOLD' (Tam), 'CUSTOM'
  final String assetType;
  final double quantity;
  /// Alış birim fiyatı (TRY)
  final double buyPriceTry;
  /// Güncel birim fiyat (TRY) - USD/EUR canlı TCMB kurundan otomatik gelir
  final double currentPriceTry;
  final DateTime updatedAt;

  InvestmentAsset({
    required this.id,
    required this.name,
    required this.assetType,
    required this.quantity,
    required this.buyPriceTry,
    required this.currentPriceTry,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();

  double get costTry => quantity * buyPriceTry;

  double valueTry({double? liveUsdTry, double? liveEurTry}) {
    final unitPrice = effectiveUnitPriceTry(
      liveUsdTry: liveUsdTry,
      liveEurTry: liveEurTry,
    );
    return quantity * unitPrice;
  }

  double effectiveUnitPriceTry({double? liveUsdTry, double? liveEurTry}) {
    if (assetType == 'USD' && liveUsdTry != null && liveUsdTry > 0) {
      return liveUsdTry;
    }
    if (assetType == 'EUR' && liveEurTry != null && liveEurTry > 0) {
      return liveEurTry;
    }
    return currentPriceTry;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'assetType': assetType,
      'quantity': quantity,
      'buyPriceTry': buyPriceTry,
      'currentPriceTry': currentPriceTry,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory InvestmentAsset.fromJson(Map<dynamic, dynamic> json) {
    final safe = Map<String, dynamic>.from(json);
    return InvestmentAsset(
      id: safe['id'] as String,
      name: safe['name'] as String,
      assetType: safe['assetType'] as String? ?? 'GAU',
      quantity: (safe['quantity'] as num).toDouble(),
      buyPriceTry: (safe['buyPriceTry'] as num?)?.toDouble() ?? 0.0,
      currentPriceTry: (safe['currentPriceTry'] as num?)?.toDouble() ?? 0.0,
      updatedAt: safe['updatedAt'] != null
          ? DateTime.parse(safe['updatedAt'] as String)
          : DateTime.now(),
    );
  }

  InvestmentAsset copyWith({
    String? id,
    String? name,
    String? assetType,
    double? quantity,
    double? buyPriceTry,
    double? currentPriceTry,
    DateTime? updatedAt,
  }) {
    return InvestmentAsset(
      id: id ?? this.id,
      name: name ?? this.name,
      assetType: assetType ?? this.assetType,
      quantity: quantity ?? this.quantity,
      buyPriceTry: buyPriceTry ?? this.buyPriceTry,
      currentPriceTry: currentPriceTry ?? this.currentPriceTry,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Akıllı Bildirim Merkezi öğesi
class AppAlert {
  final String id;
  final String title;
  final String subtitle;
  final String severity; // 'danger', 'warning', 'info'
  final String category; // 'debt', 'budget', 'card', 'subscription', 'savings'

  const AppAlert({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.severity,
    required this.category,
  });
}

/// Arama filtre modeli
class TransactionFilter {
  String? searchQuery;
  DateTime? startDate;
  DateTime? endDate;
  String? selectedCategory;
  String? selectedTag;
  String? transactionType; // 'all', 'gelir', 'gider'
  String? sortBy; // 'date_newest', 'date_oldest', 'amount_highest', 'amount_lowest'

  TransactionFilter({
    this.searchQuery,
    this.startDate,
    this.endDate,
    this.selectedCategory,
    this.selectedTag,
    this.transactionType = 'all',
    this.sortBy = 'date_newest',
  });

  int get activeFilterCount {
    var count = 0;
    if (startDate != null || endDate != null) count++;
    if (selectedCategory != null && selectedCategory!.isNotEmpty) count++;
    if (selectedTag != null && selectedTag!.isNotEmpty) count++;
    if (transactionType != null && transactionType != 'all') count++;
    if (sortBy != null && sortBy != 'date_newest') count++;
    return count;
  }
}
