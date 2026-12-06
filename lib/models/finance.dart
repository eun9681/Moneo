library;

import '../util/format.dart';

// 어떤 값이든 정수로 변환 
int _toInt(Object? value) {
  if (value is num) {
    return value.toInt();
  }
  return 0;
}

// 문자열 날짜를 DateTime으로 변환
DateTime? _toDate(Object? value) {
  if (value == null) {
    return null;
  }
  return DateTime.parse(value as String);
}

// 주간 달력에 표시할 하루 지출
class DailyExpense {
  DailyExpense({
    required this.date,
    required this.total,
  });

  final DateTime date;
  final int total;
}

// 카테고리별 지출 합계와 비율
class CategoryTotal {
  CategoryTotal({
    required this.categoryId,
    required this.categoryName,
    required this.total,
    required this.ratio,
    this.icon,
    this.color,
    this.count = 0,
    this.previousTotal = 0,
  });

  final String categoryId;
  final String categoryName;
  final String? icon;
  final String? color;
  final int total;
  final double ratio; // 총지출 대비 비율
  final int count;
  final int previousTotal; // 지난달 같은 카테고리 지출
}

// 월별 소비 그래프에 표시할 한 달 지출
class MonthlyTrend {
  MonthlyTrend({
    required this.month,
    required this.totalExpense,
  });

  final DateTime month;
  final int totalExpense;
}

// 예산과 실제 지출
class Budget {
  Budget({
    required this.id,
    required this.targetMonth,
    required this.budgetAmount,
    required this.spentAmount,
    this.categoryId,
    this.categoryName,
    this.categoryIcon,
    this.categoryColor,
  });

  final String id;
  final String? categoryId;
  final String? categoryName;
  final String? categoryIcon;
  final String? categoryColor;
  final DateTime targetMonth;
  final int budgetAmount;
  final int spentAmount;

  // 월 전체 총예산인지 여부
  bool get isTotal {
    return categoryId == null;
  }

  // 남은 예산
  int get remaining {
    return budgetAmount - spentAmount;
  }

  // 예산 초과 여부
  bool get exceeded {
    return spentAmount > budgetAmount;
  }

  // 예산 사용 비율
  double get usage {
    if (budgetAmount == 0) {
      return 0;
    }
    return spentAmount / budgetAmount;
  }

  factory Budget.fromJson(Map<String, dynamic> json) {
    final monthStr = json['targetMonth'] as String;

    return Budget(
      id: json['id'] as String,
      categoryId: json['categoryId'] as String?,
      categoryName: json['categoryName'] as String?,
      categoryIcon: json['categoryIcon'] as String?,
      categoryColor: json['categoryColor'] as String?,
      targetMonth: DateTime.parse('$monthStr-01'),
      budgetAmount: _toInt(json['budgetAmount']),
      spentAmount: _toInt(json['spentAmount']),
    );
  }
}

// 예산을 추가하거나 수정할 때 입력한 값
class BudgetInput {
  BudgetInput({
    required this.ownerId,
    required this.month,
    required this.amount,
    this.categoryId,
  });

  final String ownerId;
  final DateTime month;
  final int amount;
  final String? categoryId;

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {
      'ownerId': ownerId,
      'targetMonth': monthText(month),
      'budgetAmount': amount,
    };

    if (categoryId != null) {
      data['categoryId'] = categoryId;
    }

    return data;
  }
}

// 고정지출 결제 주기
enum PaymentCycle {
  weekly('WEEKLY', '매주'),
  monthly('MONTHLY', '매월'),
  yearly('YEARLY', '매년');

  const PaymentCycle(this.code, this.label);

  final String code;
  final String label;

  static PaymentCycle of(String code) {
    for (final item in values) {
      if (item.code == code) {
        return item;
      }
    }
    throw ArgumentError('알 수 없는 결제 주기입니다: $code');
  }
}

const List<String> _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

// 기기에 저장한 고정지출과 결제 일정
class FixedExpense {
  FixedExpense({
    required this.id,
    required this.name,
    required this.amount,
    required this.cycle,
    required this.paymentDay,
    this.paymentMonth,
    this.categoryId,
    this.categoryName,
    this.upcomingDate,
    this.active = true,
  });

  final String id;
  final String name;
  final int amount;
  final PaymentCycle cycle;
  final int paymentDay;
  final int? paymentMonth;
  final String? categoryId;
  final String? categoryName;
  final DateTime? upcomingDate; // 앱에서 계산한 다음 결제일
  final bool active;

  // 화면 표시용 주기 문구
  String get scheduleLabel {
    switch (cycle) {
      case PaymentCycle.weekly:
        final weekdayName = _weekdays[paymentDay - 1];
        return '매주 $weekdayName요일';
      case PaymentCycle.monthly:
        return '매월 $paymentDay일';
      case PaymentCycle.yearly:
        return '매년 $paymentMonth월 $paymentDay일';
    }
  }

  // 기준일로부터 다음 결제일 계산
  DateTime nextPay(DateTime date) {
    final today = dateOnly(date);

    // 1. 매주 결제하는 경우
    if (cycle == PaymentCycle.weekly) {
      final daysUntilPay = _daysToPay(today);
      return today.add(Duration(days: daysUntilPay));
    }

    // 2. 매월 또는 매년 결제하는 경우
    int targetMonth;
    if (cycle == PaymentCycle.yearly) {
      targetMonth = paymentMonth!;
    } else {
      targetMonth = today.month;
    }

    final thisCyclePayDate = _payDate(today.year, targetMonth);

    // 이번 주기 결제일이 아직 지나지 않았거나 오늘이라면 그대로 반환
    if (!thisCyclePayDate.isBefore(today)) {
      return thisCyclePayDate;
    }

    // 이미 지났다면 다음 주기로 계산
    if (cycle == PaymentCycle.yearly) {
      return _payDate(today.year + 1, targetMonth);
    } else {
      return _payDate(today.year, targetMonth + 1);
    }
  }

  // 특정 달에 나가는 총 고정지출 비용 계산
  int monthCost(DateTime month) {
    if (!active) {
      return 0;
    }

    switch (cycle) {
      case PaymentCycle.weekly:
        final firstDay = DateTime(month.year, month.month, 1);
        final lastDay = DateTime(month.year, month.month + 1, 0).day;

        // 해당 달의 첫 결제일 계산
        final firstPaymentDay = 1 + _daysToPay(firstDay);
        // 남은 일수를 7로 나누어 추가 결제 횟수 계산
        final extraWeeks = ((lastDay - firstPaymentDay) / 7).floor();
        final paymentCount = 1 + extraWeeks;

        return amount * paymentCount;

      case PaymentCycle.monthly:
        return amount;

      case PaymentCycle.yearly:
        if (paymentMonth == month.month) {
          return amount;
        }
        return 0;
    }
  }

  // 기준 요일로부터 다음 결제 요일까지 며칠 남았는지 계산
  int _daysToPay(DateTime date) {
    return (paymentDay - date.weekday) % 7;
  }

  // 해당 연, 월의 실제 결제일 반환
  DateTime _payDate(int year, int month) {
    final lastDayOfMonth = DateTime(year, month + 1, 0).day;
    final actualDay = paymentDay > lastDayOfMonth ? lastDayOfMonth : paymentDay;
    return DateTime(year, month, actualDay);
  }

  factory FixedExpense.fromJson(Map<String, dynamic> json) {
    final rawMonth = json['paymentMonth'];
    int? parsedMonth;
    if (rawMonth is num) {
      parsedMonth = rawMonth.toInt();
    }

    final rawActive = json['isActive'];
    bool isActive = true;
    if (rawActive is bool) {
      isActive = rawActive;
    }

    return FixedExpense(
      id: json['id'] as String,
      name: json['name'] as String,
      amount: _toInt(json['amount']),
      cycle: PaymentCycle.of(json['paymentCycle'] as String),
      paymentDay: _toInt(json['paymentDay']),
      paymentMonth: parsedMonth,
      categoryId: json['categoryId'] as String?,
      categoryName: json['categoryName'] as String?,
      upcomingDate: _toDate(json['upcomingPaymentDate']),
      active: isActive,
    );
  }
}

// 고정지출을 추가하거나 수정할 때 입력한 값
class FixedExpenseInput {
  FixedExpenseInput({
    required this.ownerId,
    required this.name,
    required this.amount,
    required this.cycle,
    required this.paymentDay,
    this.paymentMonth,
    this.categoryId,
  });

  final String ownerId;
  final String name;
  final int amount;
  final PaymentCycle cycle;
  final int paymentDay;
  final int? paymentMonth;
  final String? categoryId;

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {
      'ownerId': ownerId,
      'name': name.trim(),
      'amount': amount,
      'paymentCycle': cycle.code,
      'paymentDay': paymentDay,
      'isActive': true,
    };

    if (cycle == PaymentCycle.yearly) {
      data['paymentMonth'] = paymentMonth;
    }

    if (categoryId != null) {
      data['categoryId'] = categoryId;
    }

    return data;
  }
}

// 소비 분석 상태
enum AnalysisStatus {
  completed,
  insufficientData,
}

// 소비 분석 상태와 지출 증감률
class AiAnalysis {
  const AiAnalysis({
    required this.status,
    this.expenseChangeRate,
  });

  final double? expenseChangeRate; // 지난달 대비 지출 증감률
  final AnalysisStatus status;
}
