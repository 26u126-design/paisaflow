import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'models.dart';
import 'presets.dart';

enum TimeFilter { day, week, month }

class ExpenseStore extends ChangeNotifier {
  final bool useDatabase;
  Database? _db;

  List<Account> accounts = List.of(AppPresets.defaultAccounts);
  List<ExpenseCategory> categories = List.of(AppPresets.defaultCategories);
  List<ExpenseTxn> transactions = [];
  List<MerchantRule> rules = List.of(AppPresets.defaultMerchantRules);
  Set<String> allowedPackages =
      AppPresets.defaultUpiApps.map((e) => e['pkg']!).toSet();

  String? selectedAccountId; // null == All
  TimeFilter timeFilter = TimeFilter.month;
  int monthlyBudgetPaise = AppPresets.defaultMonthlyBudgetPaise;
  bool hideBalances = false;
  bool initialized = false;

  ExpenseStore({this.useDatabase = true});

  Future<void> init() async {
    if (initialized) return;
    if (useDatabase) {
      await _openDb();
      final prefs = await SharedPreferences.getInstance();
      monthlyBudgetPaise = prefs.getInt('monthly_budget_paise') ??
          AppPresets.defaultMonthlyBudgetPaise;
      hideBalances = prefs.getBool('hide_balances') ?? false;
      final savedPkgs = prefs.getStringList('allowed_packages');
      if (savedPkgs != null && savedPkgs.isNotEmpty) {
        allowedPackages = savedPkgs.toSet();
      }
      await _loadFromDb();
    } else {
      transactions = AppPresets.buildDemoTransactions(DateTime.now());
    }
    initialized = true;
    notifyListeners();
  }

  Future<void> _openDb() async {
    final dbPath = p.join(await getDatabasesPath(), 'paisaflow.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE accounts(
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            type TEXT NOT NULL,
            balance_paise INTEGER NOT NULL,
            color_value INTEGER NOT NULL,
            icon_code INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE transactions(
            id TEXT PRIMARY KEY,
            amount_paise INTEGER NOT NULL,
            direction TEXT NOT NULL,
            account_id TEXT NOT NULL,
            to_account_id TEXT,
            category_id TEXT NOT NULL,
            merchant TEXT NOT NULL,
            note TEXT NOT NULL,
            source TEXT NOT NULL,
            dedup_hash TEXT,
            needs_review INTEGER NOT NULL,
            is_atm_suggestion INTEGER NOT NULL,
            occurred_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE merchant_rules(
            pattern TEXT PRIMARY KEY,
            category_id TEXT NOT NULL
          )
        ''');

        for (final acc in AppPresets.defaultAccounts) {
          await db.insert('accounts', acc.toMap());
        }
        for (final rule in AppPresets.defaultMerchantRules) {
          await db.insert('merchant_rules', rule.toMap());
        }
        for (final tx in AppPresets.buildDemoTransactions(DateTime.now())) {
          await db.insert('transactions', tx.toMap());
        }
      },
    );
  }

  Future<void> _loadFromDb() async {
    final db = _db;
    if (db == null) return;

    final accRows = await db.query('accounts');
    if (accRows.isNotEmpty) {
      accounts = accRows.map((m) {
        final preset = AppPresets.defaultAccounts.firstWhere(
          (a) => a.id == m['id'],
          orElse: () => AppPresets.defaultAccounts.first,
        );
        return Account(
          id: m['id'] as String,
          name: m['name'] as String,
          type: AccountType.values.byName(m['type'] as String),
          balancePaise: m['balance_paise'] as int,
          colorValue: m['color_value'] as int,
          icon: preset.icon,
        );
      }).toList();
    }

    final ruleRows = await db.query('merchant_rules');
    if (ruleRows.isNotEmpty) {
      rules = ruleRows
          .map((m) => MerchantRule(
                pattern: m['pattern'] as String,
                categoryId: m['category_id'] as String,
              ))
          .toList();
    }

    final txRows =
        await db.query('transactions', orderBy: 'occurred_at DESC');
    transactions = txRows.map(ExpenseTxn.fromMap).toList();
  }

  // ---- Filtering & Aggregates ----

  void selectAccount(String? accountId) {
    selectedAccountId = accountId;
    notifyListeners();
  }

  void setTimeFilter(TimeFilter filter) {
    timeFilter = filter;
    notifyListeners();
  }

  Future<void> toggleHideBalances() async {
    hideBalances = !hideBalances;
    if (useDatabase) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('hide_balances', hideBalances);
    }
    notifyListeners();
  }

  Future<void> setMonthlyBudgetPaise(int paise) async {
    monthlyBudgetPaise = math.max(10000, paise);
    if (useDatabase) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('monthly_budget_paise', monthlyBudgetPaise);
    }
    notifyListeners();
  }

  Future<void> togglePackage(String pkg, bool enabled) async {
    if (enabled) {
      allowedPackages.add(pkg);
    } else {
      allowedPackages.remove(pkg);
    }
    if (useDatabase) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('allowed_packages', allowedPackages.toList());
    }
    notifyListeners();
  }

  DateTime get _periodStart {
    final now = DateTime.now();
    return switch (timeFilter) {
      TimeFilter.day => DateTime(now.year, now.month, now.day),
      TimeFilter.week =>
        DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6)),
      TimeFilter.month => DateTime(now.year, now.month, 1),
    };
  }

  List<ExpenseTxn> get filteredTransactions {
    final start = _periodStart;
    return transactions.where((t) {
      if (t.occurredAt.isBefore(start)) return false;
      if (selectedAccountId != null &&
          t.accountId != selectedAccountId &&
          t.toAccountId != selectedAccountId) {
        return false;
      }
      return true;
    }).toList();
  }

  List<ExpenseTxn> get pendingReviews =>
      transactions.where((t) => t.needsReview).toList();

  int get totalBalancePaise {
    if (selectedAccountId == null) {
      return accounts
          .where((a) => a.type != AccountType.credit)
          .fold(0, (s, a) => s + a.balancePaise);
    }
    return accounts
        .firstWhere((a) => a.id == selectedAccountId,
            orElse: () => accounts.first)
        .balancePaise;
  }

  int get periodExpensePaise => filteredTransactions
      .where((t) => t.direction == TxnDirection.debit && !t.isAtmSuggestion)
      .fold(0, (s, t) => s + t.amountPaise);

  int get periodIncomePaise => filteredTransactions
      .where((t) => t.direction == TxnDirection.credit)
      .fold(0, (s, t) => s + t.amountPaise);

  Map<String, int> get expenseByCategory {
    final map = <String, int>{};
    for (final t in filteredTransactions) {
      if (t.direction == TxnDirection.debit && !t.isAtmSuggestion) {
        map[t.categoryId] = (map[t.categoryId] ?? 0) + t.amountPaise;
      }
    }
    return map;
  }

  Map<SpendingNature, int> get expenseByNature {
    final map = {
      SpendingNature.must: 0,
      SpendingNature.need: 0,
      SpendingNature.want: 0,
    };
    for (final t in filteredTransactions) {
      if (t.direction != TxnDirection.debit || t.isAtmSuggestion) continue;
      final cat = categoryById(t.categoryId);
      map[cat.nature] = (map[cat.nature] ?? 0) + t.amountPaise;
    }
    return map;
  }

  /// Buckwheat / Cashew style daily safe-to-spend pacing for the current month.
  BudgetPace computeBudgetPace([DateTime? reference]) {
    final now = reference ?? DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final daysTotal = DateTime(now.year, now.month + 1, 0).day;
    final daysElapsed = now.day.clamp(1, daysTotal);
    final daysLeft = math.max(1, daysTotal - now.day + 1);

    final spentThisMonth = transactions
        .where((t) =>
            !t.occurredAt.isBefore(monthStart) &&
            t.direction == TxnDirection.debit &&
            !t.isAtmSuggestion)
        .fold(0, (s, t) => s + t.amountPaise);

    final remaining = monthlyBudgetPaise - spentThisMonth;
    final dailySafe = remaining > 0 ? (remaining ~/ daysLeft) : 0;
    final progress = (spentThisMonth / monthlyBudgetPaise).clamp(0.0, 1.5);
    final expectedProgress = daysElapsed / daysTotal;

    return BudgetPace(
      budgetPaise: monthlyBudgetPaise,
      spentPaise: spentThisMonth,
      remainingPaise: remaining,
      daysTotal: daysTotal,
      daysElapsed: daysElapsed,
      daysLeft: daysLeft,
      dailySafePaise: dailySafe,
      progress: progress,
      expectedProgress: expectedProgress,
    );
  }

  ExpenseCategory categoryById(String id) => categories.firstWhere(
        (c) => c.id == id,
        orElse: () => categories.first,
      );

  Account accountById(String id) => accounts.firstWhere(
        (a) => a.id == id,
        orElse: () => accounts.first,
      );

  String guessCategoryId(String merchant, TxnDirection direction) {
    if (direction == TxnDirection.credit) return 'income';
    final lower = merchant.toLowerCase();
    for (final rule in rules) {
      if (lower.contains(rule.pattern.toLowerCase())) {
        return rule.categoryId;
      }
    }
    return 'food';
  }

  // ---- Mutations ----

  Future<void> addTransaction(ExpenseTxn txn) async {
    transactions.insert(0, txn);
    transactions.sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    await _applyBalanceDelta(txn, reverse: false);
    if (_db != null) {
      await _db!.insert('transactions', txn.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    notifyListeners();
  }

  Future<void> deleteTransaction(String id) async {
    final idx = transactions.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    final txn = transactions.removeAt(idx);
    await _applyBalanceDelta(txn, reverse: true);
    if (_db != null) {
      await _db!.delete('transactions', where: 'id = ?', whereArgs: [id]);
    }
    notifyListeners();
  }

  /// Ingests a parsed GPay / PhonePe / bank notification with dedup & ATM suggestion logic.
  Future<bool> ingestParsedNotification(ParsedNotification parsed) async {
    final exists = transactions.any((t) => t.dedupHash == parsed.dedupHash);
    if (exists) return false;

    final categoryId = parsed.isAtmWithdrawal
        ? 'transfer'
        : guessCategoryId(parsed.merchant, parsed.direction);

    final txn = ExpenseTxn(
      id: 'notif_${DateTime.now().microsecondsSinceEpoch}',
      amountPaise: parsed.amountPaise,
      direction: parsed.direction,
      accountId: 'upi_bank',
      categoryId: categoryId,
      merchant: parsed.merchant,
      note: parsed.isAtmWithdrawal
          ? 'Auto-detected ATM withdrawal. Convert to Bank → Cash transfer?'
          : 'Auto-captured (${parsed.sourcePackage.split('.').last})',
      source: TxnSource.notification,
      dedupHash: parsed.dedupHash,
      needsReview: true,
      isAtmSuggestion: parsed.isAtmWithdrawal,
      occurredAt: parsed.timestamp,
    );
    await addTransaction(txn);
    return true;
  }

  /// Confirms a pending notification and optionally teaches the auto-categorizer a new merchant rule.
  Future<void> confirmReview(
    String id, {
    required String categoryId,
    bool learnRule = true,
  }) async {
    final idx = transactions.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    final updated = transactions[idx].copyWith(
      categoryId: categoryId,
      needsReview: false,
      isAtmSuggestion: false,
    );
    transactions[idx] = updated;
    if (_db != null) {
      await _db!.update('transactions', updated.toMap(),
          where: 'id = ?', whereArgs: [id]);
    }
    if (learnRule && updated.direction == TxnDirection.debit) {
      final token = updated.merchant
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9 ]'), '')
          .trim();
      if (token.length >= 3) {
        final pattern = token.split(' ').first;
        rules.removeWhere((r) => r.pattern == pattern);
        final rule = MerchantRule(pattern: pattern, categoryId: categoryId);
        rules.add(rule);
        if (_db != null) {
          await _db!.insert('merchant_rules', rule.toMap(),
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    }
    notifyListeners();
  }

  /// Converts a flagged ATM withdrawal into a Bank → Cash Transfer so Cash Wallet stays accurate without double-counting expenses.
  Future<void> convertAtmToCashTransfer(String id) async {
    final idx = transactions.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    final oldTxn = transactions[idx];
    await _applyBalanceDelta(oldTxn, reverse: true);

    final updated = oldTxn.copyWith(
      direction: TxnDirection.transfer,
      toAccountId: 'cash',
      categoryId: 'transfer',
      note: 'ATM withdrawal moved to Cash wallet',
      needsReview: false,
      isAtmSuggestion: false,
    );
    transactions[idx] = updated;
    await _applyBalanceDelta(updated, reverse: false);
    if (_db != null) {
      await _db!.update('transactions', updated.toMap(),
          where: 'id = ?', whereArgs: [id]);
    }
    notifyListeners();
  }

  Future<void> resetDemoData() async {
    transactions = AppPresets.buildDemoTransactions(DateTime.now());
    accounts = List.of(AppPresets.defaultAccounts);
    if (_db != null) {
      await _db!.delete('transactions');
      await _db!.delete('accounts');
      for (final a in accounts) {
        await _db!.insert('accounts', a.toMap());
      }
      for (final t in transactions) {
        await _db!.insert('transactions', t.toMap());
      }
    }
    notifyListeners();
  }

  String exportCsv() {
    final buf = StringBuffer(
        'date,direction,amount_inr,account,to_account,category,merchant,source,note\n');
    final df = DateFormat('yyyy-MM-dd HH:mm');
    for (final t in transactions) {
      final escMerchant = t.merchant.replaceAll('"', '""');
      final escNote = t.note.replaceAll('"', '""');
      buf.writeln(
        '${df.format(t.occurredAt)},${t.direction.name},${(t.amountPaise / 100).toStringAsFixed(2)},${t.accountId},${t.toAccountId ?? ""},${t.categoryId},"$escMerchant",${t.source.name},"$escNote"',
      );
    }
    return buf.toString();
  }

  Future<void> _applyBalanceDelta(ExpenseTxn txn, {required bool reverse}) async {
    final sign = reverse ? -1 : 1;
    final fromIdx = accounts.indexWhere((a) => a.id == txn.accountId);
    if (fromIdx != -1) {
      final delta = switch (txn.direction) {
        TxnDirection.debit => -txn.amountPaise * sign,
        TxnDirection.credit => txn.amountPaise * sign,
        TxnDirection.transfer => -txn.amountPaise * sign,
      };
      accounts[fromIdx] = accounts[fromIdx].copyWith(
        balancePaise: accounts[fromIdx].balancePaise + delta,
      );
      if (_db != null) {
        await _db!.update('accounts', accounts[fromIdx].toMap(),
            where: 'id = ?', whereArgs: [accounts[fromIdx].id]);
      }
    }
    if (txn.direction == TxnDirection.transfer && txn.toAccountId != null) {
      final toIdx = accounts.indexWhere((a) => a.id == txn.toAccountId);
      if (toIdx != -1) {
        accounts[toIdx] = accounts[toIdx].copyWith(
          balancePaise: accounts[toIdx].balancePaise + (txn.amountPaise * sign),
        );
        if (_db != null) {
          await _db!.update('accounts', accounts[toIdx].toMap(),
              where: 'id = ?', whereArgs: [accounts[toIdx].id]);
        }
      }
    }
  }
}

final _inrFormatter = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);

final _inrPreciseFormatter = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
);

String formatInr(int paise, {bool hide = false, bool precise = false}) {
  if (hide) return '₹ ••••';
  final value = paise / 100.0;
  if (precise || (paise % 100 != 0)) {
    return _inrPreciseFormatter.format(value);
  }
  return _inrFormatter.format(value);
}
