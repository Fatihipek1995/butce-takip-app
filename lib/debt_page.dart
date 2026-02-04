import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'main.dart';
import 'services/currency_service.dart';

class DebtPage extends StatefulWidget {
  const DebtPage({super.key});

  @override
  State<DebtPage> createState() => _DebtPageState();
}

class _DebtPageState extends State<DebtPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late Box _debtsBox;
  List<DebtItem> _debts = [];
  bool _yukleniyor = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _debtsBox = Hive.box('debts');
    _verileriYukle();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _verileriYukle() async {
    try {
      final allDebts = _debtsBox.values.toList();
      setState(() {
        _debts = allDebts
            .map((item) {
              try {
                return DebtItem.fromJson(item as Map<String, dynamic>);
              } catch (e) {
                return null;
              }
            })
            .whereType<DebtItem>()
            .toList();
      });
    } catch (e) {
      debugPrint('Borç verileri yükleme hatası: $e');
    } finally {
      setState(() {
        _yukleniyor = false;
      });
    }
  }

  Future<void> _verileriKaydet() async {
    try {
      await _debtsBox.clear();
      for (var debt in _debts) {
        await _debtsBox.put(debt.id, debt.toJson());
      }
    } catch (e) {
      debugPrint('Borç verileri kaydetme hatası: $e');
    }
  }

  List<DebtItem> get _alacaklar => _debts.where((d) => d.type == 'Lent' && !d.isPaid).toList();
  List<DebtItem> get _borclar => _debts.where((d) => d.type == 'Borrowed' && !d.isPaid).toList();

  void _markAsPaid(DebtItem debt) {
    setState(() {
      final index = _debts.indexWhere((d) => d.id == debt.id);
      if (index != -1) {
        _debts[index] = DebtItem(
          id: debt.id,
          personName: debt.personName,
          amount: debt.amount,
          type: debt.type,
          dueDate: debt.dueDate,
          isPaid: true,
        );
      }
    });
    _verileriKaydet();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${debt.type == 'Lent' ? 'Alacak' : 'Borç'} ödendi olarak işaretlendi'),
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: FinansAppColors.primary,
                    ),
                  );
  }

  @override
  Widget build(BuildContext context) {
    if (_yukleniyor) {
      return Scaffold(
        backgroundColor: FinansAppColors.background,
        body: Center(
          child: CircularProgressIndicator(color: FinansAppColors.primary),
        ),
      );
    }

    return Scaffold(
      backgroundColor: FinansAppColors.background,
      appBar: AppBar(
        title: Text(
          'Borç Defteri',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            letterSpacing: -0.3,
            color: FinansAppColors.textDark,
          ),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: FinansAppColors.primary,
        iconTheme: const IconThemeData(color: FinansAppColors.textDark),
        bottom: TabBar(
          controller: _tabController,
          labelColor: FinansAppColors.textDark,
          unselectedLabelColor: FinansAppColors.textDark.withOpacity(0.6),
          indicatorColor: FinansAppColors.textDark,
          indicatorWeight: 3,
          tabs: const [
            Tab(icon: Icon(Icons.trending_up), text: 'Alacaklarım'),
            Tab(icon: Icon(Icons.trending_down), text: 'Borçlarım'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildDebtList(_alacaklar, FinansAppColors.incomeGreen),
          _buildDebtList(_borclar, FinansAppColors.expenseRed),
        ],
      ),
    );
  }

  Widget _buildDebtList(List<DebtItem> debts, Color color) {
    if (debts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              size: 80,
              color: FinansAppColors.textGray.withOpacity(0.5),
            ),
            const SizedBox(height: 20),
            Text(
              'Henüz kayıt yok',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: FinansAppColors.textDark,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Yeni kayıt eklemek için + butonuna tıklayın',
              style: TextStyle(
                fontSize: 15,
                color: FinansAppColors.textGray,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: debts.length,
      itemBuilder: (context, index) {
        final debt = debts[index];
        final isOverdue = debt.dueDate.isBefore(DateTime.now()) && !debt.isPaid;
        final pastelBg = color.withOpacity(0.2);
        final iconColor = color;

        return Container(
          margin: const EdgeInsets.only(bottom: 0),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: FinansAppColors.background,
            border: Border(
              bottom: BorderSide(
                color: Colors.grey[200]!,
                width: 1,
              ),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: pastelBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  debt.type == 'Lent' ? Icons.arrow_upward : Icons.arrow_downward,
                  color: iconColor,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      debt.personName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: FinansAppColors.textDark,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Vade: ${DateFormat('d MMMM yyyy', 'tr_TR').format(debt.dueDate)}',
                      style: TextStyle(
                        fontSize: 14,
                        color: isOverdue ? FinansAppColors.expenseRed : FinansAppColors.textGray,
                        fontWeight: isOverdue ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                    if (isOverdue) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Vadesi geçmiş!',
                        style: TextStyle(
                          fontSize: 12,
                          color: FinansAppColors.expenseRed,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    CurrencyManager().format(debt.amount),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: color,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => _markAsPaid(debt),
                    style: TextButton.styleFrom(
                      foregroundColor: FinansAppColors.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      minimumSize: const Size(0, 32),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Ödendi',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

