import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'main.dart';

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
                      backgroundColor: Theme.of(context).colorScheme.primary,
                    ),
                  );
  }

  @override
  Widget build(BuildContext context) {
    if (_yukleniyor) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Borç Defteri',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            letterSpacing: -0.3,
            color: theme.colorScheme.onSurface,
          ),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: theme.colorScheme.surface,
        iconTheme: IconThemeData(color: theme.colorScheme.onSurface),
        bottom: TabBar(
          controller: _tabController,
          labelColor: theme.colorScheme.primary,
          unselectedLabelColor: theme.colorScheme.onSurface.withOpacity(0.6),
          indicatorColor: theme.colorScheme.primary,
          tabs: const [
            Tab(
              icon: Icon(Icons.trending_up),
              text: 'Alacaklarım',
            ),
            Tab(
              icon: Icon(Icons.trending_down),
              text: 'Borçlarım',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildDebtList(_alacaklar, const Color(0xFF10B981)),
          _buildDebtList(_borclar, const Color(0xFFEF4444)),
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
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
            ),
            const SizedBox(height: 20),
            Text(
              'Henüz kayıt yok',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Yeni kayıt eklemek için + butonuna tıklayın',
              style: TextStyle(
                fontSize: 15,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: debts.length,
      itemBuilder: (context, index) {
        final debt = debts[index];
        final isOverdue = debt.dueDate.isBefore(DateTime.now()) && !debt.isPaid;

        final theme = Theme.of(context);
        
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(theme.brightness == Brightness.dark ? 0.3 : 0.06),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            leading: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                debt.type == 'Lent' ? Icons.arrow_upward : Icons.arrow_downward,
                color: color,
                size: 24,
              ),
            ),
            title: Text(
              debt.personName,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
                letterSpacing: -0.3,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text(
                  'Vade: ${DateFormat('d MMMM yyyy', 'tr_TR').format(debt.dueDate)}',
                  style: TextStyle(
                    fontSize: 14,
                    color: isOverdue ? const Color(0xFFEF4444) : theme.colorScheme.onSurface.withOpacity(0.6),
                    fontWeight: isOverdue ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
                if (isOverdue)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Vadesi geçmiş!',
                      style: TextStyle(
                        fontSize: 12,
                        color: const Color(0xFFEF4444),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '₺${debt.amount.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: color,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () => _markAsPaid(debt),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: Colors.white,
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
          ),
        );
      },
    );
  }
}

