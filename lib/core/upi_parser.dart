import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'models.dart';

/// Parses GPay, PhonePe, Paytm, BHIM, and Indian bank notification text on-device.
class UpiNotificationParser {
  static final RegExp _amountRegex = RegExp(
    r'(?:₹|rs\.?|inr)\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)',
    caseSensitive: false,
  );

  static final RegExp _creditRegex = RegExp(
    r'\b(received|credited|deposited|refund|cashback|got paid)\b',
    caseSensitive: false,
  );

  static final RegExp _debitRegex = RegExp(
    r'\b(paid|sent|debited|spent|withdrawn|withdrawal|purchase|txn|payment)\b',
    caseSensitive: false,
  );

  static final RegExp _atmRegex = RegExp(
    r'\b(atm|cash\s*wdl|cash\s*withdrawal|nfs\s*wdl|withdrawn\s+from\s+atm)\b',
    caseSensitive: false,
  );

  static final RegExp _merchantToRegex = RegExp(
    r'(?:paid|sent|to|at|towards)\s+(?:₹|rs\.?|inr)?\s*[0-9,.\s]*([A-Za-z0-9&._\-\s]{2,36}?)(?=\s+(?:using|via|from|on|ref|upi|avl|bal|is|for|a/c)\b|[.,\n]|$)',
    caseSensitive: false,
  );

  static final RegExp _merchantFromRegex = RegExp(
    r'(?:from|by)\s+([A-Za-z0-9&._\-\s]{2,36}?)(?=\s+(?:via|on|ref|upi|to|in|avl|bal)\b|[.,\n]|$)',
    caseSensitive: false,
  );

  static final RegExp _ignoreRegex = RegExp(
    r'\b(otp|one time password|verification code|requesting|requested|collect request|mandate|reminder|bill due|upcoming)\b',
    caseSensitive: false,
  );

  static ParsedNotification? parse({
    required String title,
    required String body,
    required String packageName,
    DateTime? timestamp,
  }) {
    final full = '${title.trim()} ${body.trim()}'.trim();
    if (full.isEmpty || _ignoreRegex.hasMatch(full)) return null;

    final amountMatch = _amountRegex.firstMatch(full);
    if (amountMatch == null) return null;

    final rawAmt = amountMatch.group(1)!.replaceAll(',', '');
    final parsedDouble = double.tryParse(rawAmt);
    if (parsedDouble == null || parsedDouble <= 0) return null;
    final amountPaise = (parsedDouble * 100).round();

    final isCredit = _creditRegex.hasMatch(full);
    final isDebit = _debitRegex.hasMatch(full);
    if (!isCredit && !isDebit) return null;

    final direction =
        (isCredit && !isDebit) || full.toLowerCase().contains('credited') || full.toLowerCase().contains('received')
            ? TxnDirection.credit
            : TxnDirection.debit;

    final isAtm = direction == TxnDirection.debit && _atmRegex.hasMatch(full);
    final merchant = _extractMerchant(
      title: title,
      body: full,
      direction: direction,
      isAtm: isAtm,
    );
    final ts = timestamp ?? DateTime.now();

    return ParsedNotification(
      amountPaise: amountPaise,
      direction: direction,
      merchant: merchant,
      rawText: full,
      sourcePackage: packageName,
      timestamp: ts,
      isAtmWithdrawal: isAtm,
      dedupHash: buildDedupHash(
        amountPaise: amountPaise,
        direction: direction,
        merchant: merchant,
        timestamp: ts,
      ),
    );
  }

  static String _extractMerchant({
    required String title,
    required String body,
    required TxnDirection direction,
    required bool isAtm,
  }) {
    if (isAtm) return 'ATM Cash Withdrawal';

    final cleanTitle = title.trim();
    // GPay often puts payee name cleanly in the title if it doesn't contain numbers/currency.
    if (cleanTitle.isNotEmpty &&
        cleanTitle.length <= 32 &&
        !_amountRegex.hasMatch(cleanTitle) &&
        !RegExp(r'^(google pay|gpay|phonepe|paytm|bhim|payment|alert|transaction)',
                caseSensitive: false)
            .hasMatch(cleanTitle)) {
      return cleanTitle;
    }

    final pattern =
        direction == TxnDirection.credit ? _merchantFromRegex : _merchantToRegex;
    final match = pattern.firstMatch(body);
    if (match != null) {
      final candidate = match.group(1)!.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (candidate.length >= 2 &&
          !RegExp(r'^(you|your|account|a/c|bank|inr|rs)$', caseSensitive: false)
              .hasMatch(candidate)) {
        return candidate;
      }
    }

    return direction == TxnDirection.credit ? 'UPI Receipt' : 'UPI Payment';
  }

  /// Deterministic dedup key bucketed into 120-second windows so bank SMS + GPay alerts don't double-count.
  static String buildDedupHash({
    required int amountPaise,
    required TxnDirection direction,
    required String merchant,
    required DateTime timestamp,
  }) {
    final normMerchant =
        merchant.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final bucket = (timestamp.millisecondsSinceEpoch ~/ 1000) ~/ 120;
    final payload = '${direction.name}|$amountPaise|$normMerchant|$bucket';
    return sha256.convert(utf8.encode(payload)).toString().substring(0, 20);
  }
}

/// Tiny safe recursive-descent evaluator for the amount-first calculator keypad.
/// Supports +, -, *, /, decimals, and parentheses without external dependencies.
class MathEvaluator {
  static double? evaluate(String raw) {
    final expr = raw
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .replaceAll(' ', '');
    if (expr.isEmpty) return null;
    try {
      final parser = _ExprParser(expr);
      final value = parser.parseExpression();
      if (!parser.isAtEnd || value.isNaN || value.isInfinite) return null;
      return value;
    } catch (_) {
      return null;
    }
  }
}

class _ExprParser {
  final String input;
  int pos = 0;

  _ExprParser(this.input);

  bool get isAtEnd => pos >= input.length;

  double parseExpression() {
    var left = parseTerm();
    while (!isAtEnd && (input[pos] == '+' || input[pos] == '-')) {
      final op = input[pos++];
      final right = parseTerm();
      left = op == '+' ? left + right : left - right;
    }
    return left;
  }

  double parseTerm() {
    var left = parseFactor();
    while (!isAtEnd && (input[pos] == '*' || input[pos] == '/')) {
      final op = input[pos++];
      final right = parseFactor();
      if (op == '/') {
        if (right == 0) throw const FormatException('Division by zero');
        left /= right;
      } else {
        left *= right;
      }
    }
    return left;
  }

  double parseFactor() {
    if (isAtEnd) throw const FormatException('Unexpected end');
    if (input[pos] == '+') {
      pos++;
      return parseFactor();
    }
    if (input[pos] == '-') {
      pos++;
      return -parseFactor();
    }
    if (input[pos] == '(') {
      pos++;
      final value = parseExpression();
      if (isAtEnd || input[pos] != ')') {
        throw const FormatException('Missing closing paren');
      }
      pos++;
      return value;
    }
    final start = pos;
    while (!isAtEnd &&
        ((input.codeUnitAt(pos) >= 48 && input.codeUnitAt(pos) <= 57) ||
            input[pos] == '.')) {
      pos++;
    }
    if (start == pos) throw const FormatException('Expected number');
    return double.parse(input.substring(start, pos));
  }
}
