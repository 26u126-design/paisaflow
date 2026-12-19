import 'package:flutter/material.dart';

enum AccountType { upiBank, cash, credit }

enum TxnDirection { debit, credit, transfer }

enum SpendingNature { must, need, want }

enum TxnSource { manualCash, manualUpi, notification, csvImport }

class Account {
  final String id;
  final String name;
  final AccountType type;
  final int balancePaise;
  final int colorValue;
  final IconData icon;

  const Account({
    required this.id,
    required this.name,
    required this.type,
    required this.balancePaise,
    required this.colorValue,
    required this.icon,
  });

  Account copyWith({int? balancePaise, String? name}) => Account(
        id: id,
        name: name ?? this.name,
        type: type,
        balancePaise: balancePaise ?? this.balancePaise,
        colorValue: colorValue,
        icon: icon,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'type': type.name,
        'balance_paise': balancePaise,
        'color_value': colorValue,
        'icon_code': icon.codePoint,
      };
}

class ExpenseCategory {
  final String id;
  final String name;
  final IconData icon;
  final int colorValue;
  final TxnDirection kind;
  final SpendingNature nature;
  final int monthlyLimitPaise;

  const ExpenseCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.colorValue,
    this.kind = TxnDirection.debit,
    required this.nature,
    this.monthlyLimitPaise = 0,
  });
}

class ExpenseTxn {
  final String id;
  final int amountPaise;
  final TxnDirection direction;
  final String accountId;
  final String? toAccountId;
  final String categoryId;
  final String merchant;
  final String note;
  final TxnSource source;
  final String? dedupHash;
  final bool needsReview;
  final bool isAtmSuggestion;
  final DateTime occurredAt;

  const ExpenseTxn({
    required this.id,
    required this.amountPaise,
    required this.direction,
    required this.accountId,
    this.toAccountId,
    required this.categoryId,
    required this.merchant,
    this.note = '',
    required this.source,
    this.dedupHash,
    this.needsReview = false,
    this.isAtmSuggestion = false,
    required this.occurredAt,
  });

  ExpenseTxn copyWith({
    int? amountPaise,
    TxnDirection? direction,
    String? accountId,
    String? toAccountId,
    String? categoryId,
    String? merchant,
    String? note,
    bool? needsReview,
    bool? isAtmSuggestion,
    DateTime? occurredAt,
  }) =>
      ExpenseTxn(
        id: id,
        amountPaise: amountPaise ?? this.amountPaise,
        direction: direction ?? this.direction,
        accountId: accountId ?? this.accountId,
        toAccountId: toAccountId ?? this.toAccountId,
        categoryId: categoryId ?? this.categoryId,
        merchant: merchant ?? this.merchant,
        note: note ?? this.note,
        source: source,
        dedupHash: dedupHash,
        needsReview: needsReview ?? this.needsReview,
        isAtmSuggestion: isAtmSuggestion ?? this.isAtmSuggestion,
        occurredAt: occurredAt ?? this.occurredAt,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'amount_paise': amountPaise,
        'direction': direction.name,
        'account_id': accountId,
        'to_account_id': toAccountId,
        'category_id': categoryId,
        'merchant': merchant,
        'note': note,
        'source': source.name,
        'dedup_hash': dedupHash,
        'needs_review': needsReview ? 1 : 0,
        'is_atm_suggestion': isAtmSuggestion ? 1 : 0,
        'occurred_at': occurredAt.millisecondsSinceEpoch,
      };

  static ExpenseTxn fromMap(Map<String, Object?> m) => ExpenseTxn(
        id: m['id'] as String,
        amountPaise: m['amount_paise'] as int,
        direction: TxnDirection.values.byName(m['direction'] as String),
        accountId: m['account_id'] as String,
        toAccountId: m['to_account_id'] as String?,
        categoryId: m['category_id'] as String,
        merchant: m['merchant'] as String,
        note: (m['note'] as String?) ?? '',
        source: TxnSource.values.byName(m['source'] as String),
        dedupHash: m['dedup_hash'] as String?,
        needsReview: (m['needs_review'] as int? ?? 0) == 1,
        isAtmSuggestion: (m['is_atm_suggestion'] as int? ?? 0) == 1,
        occurredAt:
            DateTime.fromMillisecondsSinceEpoch(m['occurred_at'] as int),
      );
}

class MerchantRule {
  final String pattern;
  final String categoryId;

  const MerchantRule({required this.pattern, required this.categoryId});

  Map<String, Object?> toMap() => {
        'pattern': pattern,
        'category_id': categoryId,
      };
}

class ParsedNotification {
  final int amountPaise;
  final TxnDirection direction;
  final String merchant;
  final String rawText;
  final String sourcePackage;
  final DateTime timestamp;
  final bool isAtmWithdrawal;
  final String dedupHash;

  const ParsedNotification({
    required this.amountPaise,
    required this.direction,
    required this.merchant,
    required this.rawText,
    required this.sourcePackage,
    required this.timestamp,
    required this.isAtmWithdrawal,
    required this.dedupHash,
  });
}

class BudgetPace {
  final int budgetPaise;
  final int spentPaise;
  final int remainingPaise;
  final int daysTotal;
  final int daysElapsed;
  final int daysLeft;
  final int dailySafePaise;
  final double progress;
  final double expectedProgress;

  const BudgetPace({
    required this.budgetPaise,
    required this.spentPaise,
    required this.remainingPaise,
    required this.daysTotal,
    required this.daysElapsed,
    required this.daysLeft,
    required this.dailySafePaise,
    required this.progress,
    required this.expectedProgress,
  });
}
