library;

import '../util/format.dart';

enum TxType {
  income('INCOME', '수입'),
  expense('EXPENSE', '지출');

  const TxType(this.code, this.label);

  final String code;
  final String label;

  // 문자열 코드 TxType 찾기
  static TxType of(String code) {
    for (final item in values) {
      if (item.code == code) {
        return item;
      }
    }
    throw ArgumentError('알 수 없는 거래 타입입니다: $code');
  }
}

// 결제 수단
enum PaymentMethod {
  card('CARD', '카드'),
  cash('CASH', '현금'),
  transfer('TRANSFER', '계좌이체'),
  etc('ETC', '기타');

  const PaymentMethod(this.code, this.label);

  final String code;
  final String label;

  // 문자열 코드로 PaymentMethod 찾기 (없으면 null)
  static PaymentMethod? of(String? code) {
    if (code == null) {
      return null;
    }

    for (final item in values) {
      if (item.code == code) {
        return item;
      }
    }
    return null;
  }
}

// 사용자 정보
class AppUser {
  AppUser({
    required this.id,
    required this.name,
    this.createdAt,
  });

  final String id;
  final String name;
  final DateTime? createdAt; // 가입일 (마이페이지 "기록 N일째" 계산용)
}

// 카테고리 정보
class Category {
  Category({
    required this.id,
    required this.name,
    required this.type,
    this.icon,
    this.color,
  });

  final String id;
  final String name;
  final TxType type;
  final String? icon;
  final String? color;
}

// 거래 내역
class Transaction {
  Transaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.categoryId,
    required this.categoryName,
    required this.date,
    this.categoryIcon,
    this.categoryColor,
    this.description,
    this.paymentMethod,
  });

  final String id;
  final TxType type;
  final int amount;
  final String categoryId;
  final String categoryName;
  final String? categoryIcon;
  final String? categoryColor;
  final String? description;
  final DateTime date;
  final PaymentMethod? paymentMethod;

  // 목록에 보여줄 제목
  String get title {
    final text = description;
    if (text == null || text.isEmpty) {
      return categoryName;
    }
    return text;
  }

  // 서버에서 받은 JSON 데이터를 Transaction 객체로 변환
  factory Transaction.fromJson(Map<String, dynamic> json) {
    final rawAmount = json['amount'] as num;
    final rawDate = json['transactionDate'] as String;
    final rawPayment = json['paymentMethod'] as String?;

    return Transaction(
      id: json['id'] as String,
      type: TxType.of(json['type'] as String),
      amount: rawAmount.toInt(),
      categoryId: json['categoryId'] as String,
      categoryName: json['categoryName'] as String,
      categoryIcon: json['categoryIcon'] as String?,
      categoryColor: json['categoryColor'] as String?,
      description: json['description'] as String?,
      date: DateTime.parse(rawDate),
      paymentMethod: PaymentMethod.of(rawPayment),
    );
  }
}

// 거래를 추가하거나 수정할 때 서버로 보낼 입력값
class NewTransaction {
  NewTransaction({
    required this.ownerId,
    required this.type,
    required this.amount,
    required this.categoryId,
    required this.date,
    this.description,
    this.paymentMethod,
  });

  final String ownerId;
  final TxType type;
  final int amount;
  final String categoryId;
  final DateTime date;
  final String? description;
  final PaymentMethod? paymentMethod;

  // 객체를 서버 전송용 JSON(Map)으로 변환
  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {
      'ownerId': ownerId,
      'type': type.code,
      'amount': amount,
      'categoryId': categoryId,
      'transactionDate': dateText(date),
    };

    // 내용이 있을 때만 추가
    final desc = description;
    if (desc != null && desc.trim().isNotEmpty) {
      data['description'] = desc.trim();
    }

    // 결제 수단이 선택되었을 때만 추가
    final method = paymentMethod;
    if (method != null) {
      data['paymentMethod'] = method.code;
    }

    return data;
  }
}

// 이번 달 현황
class MonthlySummary {
  MonthlySummary({
    required this.totalIncome,
    required this.totalExpense,
    this.totalBudget,
    this.remainingBudget,
    this.budgetUsageRate,
    this.budgetExceeded = false,
    this.fixedExpenseTotal = 0,
  });

  final int totalIncome;
  final int totalExpense;
  final int? totalBudget;
  final int? remainingBudget;
  final double? budgetUsageRate; // 예산 사용률(%) — 총예산
  final bool budgetExceeded;
  final int fixedExpenseTotal;
}
