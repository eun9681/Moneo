import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import '../models/finance.dart';
import '../models/models.dart';
import '../util/format.dart';
import 'storage.dart';

// 가계부 데이터를 계산, 기록은 localstorage를 통해 기기에 저장
class LocalMoneoApi {
  LocalMoneoApi({SharedPreferencesAsync? preferences})
    : _storage = LocalStorage(preferences);

  final LocalStorage _storage;

  // 계정 연결 전 이 기기의 가계부를 구분하는 고정 ID를 사용
  static const _profileId = 'local';
  static final _random = math.Random.secure();
  static final _categories = <Category>[
    _makeTag('food', '식비', expenseColor: '#880034'),
    _makeTag('cafe', '카페·간식', expenseColor: '#A55B76'),
    _makeTag('bag', '쇼핑', expenseColor: '#AD624F'),
    _makeTag('bus', '교통', expenseColor: '#496D8F'),
    _makeTag('home', '주거·통신', expenseColor: '#516576'),
    _makeTag('film', '문화생활', expenseColor: '#72568F'),
    _makeTag('cart', '생활용품', expenseColor: '#527765'),
    _makeTag('health', '건강', expenseColor: '#9A5D42'),
    _makeTag('book', '교육', expenseColor: '#556C94'),
    _makeTag('gift', '선물·경조사', expenseColor: '#8F5C6E'),
    _makeTag('etc-expense', '기타 지출', expenseColor: '#697383'),
    _makeTag('salary', '급여'),
    _makeTag('allowance', '용돈'),
    _makeTag('side', '부수입'),
    _makeTag('interest', '이자'),
    _makeTag('etc-income', '기타 수입'),
  ];

  // 색을 지정한 항목은 지출, 나머지는 공통 색을 쓰는 수입 항목
  static Category _makeTag(String id, String name, {String? expenseColor}) =>
      Category(
        id: id,
        name: name,
        type: expenseColor == null ? TxType.income : TxType.expense,
        icon: id,
        color: expenseColor ?? '#496D8F',
      );

  // 랜덤 id 생성
  String _newId() {
    final id = StringBuffer();
    for (var i = 0; i < 16; i++) {
      final number = _random.nextInt(256);
      id.write(number.toRadixString(16).padLeft(2, '0'));
    }
    return id.toString();
  }

  Future<AppUser> openProfile() async {
    final createdAt = await _storage.profileDate();
    return AppUser(id: _profileId, name: '사용자', createdAt: createdAt);
  }

  Future<List<Category>> categories({TxType? type}) async => [
    for (final category in _categories)
      if (type == null || category.type == type) category,
  ];

  Category? _findTag(String? categoryId) {
    return _categories
        .where((category) => category.id == categoryId)
        .firstOrNull;
  }

  // 불러온 목록 복사 및 정렬
  List<T> _sorted<T>(Iterable<T> items, Comparator<T> compare) {
    final result = items.toList();
    result.sort(compare);
    return result;
  }

  Future<List<Map<String, dynamic>>> _userRows(
    RecordCollection collection,
    String ownerId,
  ) => _storage.readRows(collection, ownerId: ownerId);

  // 수입·지출 기록

  Future<List<Transaction>> _allEntries(String ownerId) async {
    final records = await _userRows(RecordCollection.transactions, ownerId);
    return _sorted(
      records.map(Transaction.fromJson),
      (a, b) => b.date.compareTo(a.date),
    );
  }

  bool _sameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  Iterable<Transaction> _inMonth(
    Iterable<Transaction> entries,
    DateTime month,
  ) => entries.where((entry) => _sameMonth(entry.date, month));

  int _sum(
    Iterable<Transaction> transactions,
    TxType type, {
    String? categoryId,
  }) {
    var total = 0;
    for (final entry in transactions) {
      if (entry.type != type) continue;
      if (categoryId != null && entry.categoryId != categoryId) continue;
      total += entry.amount;
    }
    return total;
  }

  Future<List<Transaction>> getEntries(String ownerId, DateTime month) async {
    final entries = await _allEntries(ownerId);
    return _inMonth(entries, month).toList();
  }

  Future<List<Transaction>> dayEntries(String ownerId, DateTime date) async {
    final entries = await getEntries(ownerId, date);
    return entries.where((entry) => entry.date.day == date.day).toList();
  }

  Future<List<Transaction>> tagEntries(
    String ownerId,
    DateTime month,
    String categoryId,
  ) async {
    final entries = await getEntries(ownerId, month);
    return entries
        .where(
          (entry) =>
              entry.type == TxType.expense && entry.categoryId == categoryId,
        )
        .toList();
  }

  Future<Transaction> _saveEntry(String id, NewTransaction input) async {
    final category = _findTag(input.categoryId);
    if (input.amount <= 0 || category == null || category.type != input.type) {
      throw LocalDataException(message: '금액과 카테고리를 확인해 주세요.');
    }
    // 표시용 카테고리 이름과 색을 붙여 저장
    final record = {
      ...input.toJson(),
      'id': id,
      'categoryName': category.name,
      'categoryIcon': category.icon,
      'categoryColor': category.color,
    };
    await _storage.saveRow(RecordCollection.transactions, id, record);
    return Transaction.fromJson(record);
  }

  Future<Transaction> addEntry(NewTransaction tx) => _saveEntry(_newId(), tx);

  Future<Transaction> editEntry(String id, NewTransaction tx) =>
      _saveEntry(id, tx);

  Future<void> removeEntry(String ownerId, String transactionId) =>
      _storage.removeRow(RecordCollection.transactions, transactionId);

  // 소비 통계

  Future<MonthlySummary> summary(String ownerId, DateTime month) async {
    final monthEntries = await getEntries(ownerId, month);
    final totalIncome = _sum(monthEntries, TxType.income);
    final totalExpense = _sum(monthEntries, TxType.expense);

    final budgets = await _monthBudgets(ownerId, month, monthEntries);
    final monthlyBudget = budgets.where((budget) => budget.isTotal).firstOrNull;
    final fixedTotal = await fixedCost(ownerId, month);

    return MonthlySummary(
      totalIncome: totalIncome,
      totalExpense: totalExpense,
      totalBudget: monthlyBudget?.budgetAmount,
      remainingBudget: monthlyBudget?.remaining,
      budgetUsageRate: monthlyBudget == null ? null : monthlyBudget.usage * 100,
      budgetExceeded: monthlyBudget?.exceeded ?? false,
      fixedExpenseTotal: fixedTotal,
    );
  }

  Future<List<DailyExpense>> weekly(String ownerId, DateTime date) async {
    final monday = DateTime(date.year, date.month, date.day - date.weekday + 1);
    final entries = await _allEntries(ownerId);
    return List.generate(7, (offset) {
      final day = DateTime(monday.year, monday.month, monday.day + offset);
      final entriesForDay = entries.where((entry) => entry.date == day);
      final total = _sum(entriesForDay, TxType.expense);
      return DailyExpense(date: day, total: total);
    });
  }

  Future<_ExpenseComparison> _compareSpending(
    String ownerId,
    DateTime month,
  ) async {
    final today = DateTime.now();
    final previousMonth = DateTime(month.year, month.month - 1);
    // 진행 중인 달은 지난달도 같은 날짜까지만 비교
    final lastDay = _sameMonth(month, today) ? today.day : null;
    final entries = await _allEntries(ownerId);
    final expenses = entries.where((entry) {
      if (entry.type != TxType.expense) return false;
      return lastDay == null || entry.date.day <= lastDay;
    });
    return _ExpenseComparison(
      current: _inMonth(expenses, month).toList(),
      previous: _inMonth(expenses, previousMonth).toList(),
    );
  }

  List<CategoryTotal> _tagTotals(_ExpenseComparison expenses) {
    final entriesByCategory = <String, List<Transaction>>{};
    for (final entry in expenses.current) {
      final group = entriesByCategory.putIfAbsent(entry.categoryId, () => []);
      group.add(entry);
    }
    final monthlyExpense = _sum(expenses.current, TxType.expense);
    final totals = entriesByCategory.values.map((entries) {
      final categoryEntry = entries.first;
      final amount = _sum(entries, TxType.expense);
      final previousAmount = _sum(
        expenses.previous,
        TxType.expense,
        categoryId: categoryEntry.categoryId,
      );
      return CategoryTotal(
        categoryId: categoryEntry.categoryId,
        categoryName: categoryEntry.categoryName,
        icon: categoryEntry.categoryIcon,
        color: categoryEntry.categoryColor,
        total: amount,
        ratio: amount / monthlyExpense * 100,
        count: entries.length,
        previousTotal: previousAmount,
      );
    });
    return _sorted(totals, (a, b) => b.total.compareTo(a.total));
  }

  Future<List<CategoryTotal>> tagTotals(String ownerId, DateTime month) async {
    final expenses = await _compareSpending(ownerId, month);
    return _tagTotals(expenses);
  }

  Future<List<MonthlyTrend>> monthTotals(String ownerId, DateTime month) async {
    final entries = await _allEntries(ownerId);
    final firstMonth = month.month - 5;
    return List.generate(6, (offset) {
      final targetMonth = DateTime(month.year, firstMonth + offset);
      final monthEntries = _inMonth(entries, targetMonth);
      return MonthlyTrend(
        month: targetMonth,
        totalExpense: _sum(monthEntries, TxType.expense),
      );
    });
  }

  Future<AiAnalysis> analyze(String ownerId, DateTime month) async {
    const minimum = 10;
    final comparison = await _compareSpending(ownerId, month);
    if (comparison.current.length < minimum) {
      return const AiAnalysis(status: AnalysisStatus.insufficientData);
    }
    final current = _sum(comparison.current, TxType.expense);
    final previous = _sum(comparison.previous, TxType.expense);
    return AiAnalysis(
      status: AnalysisStatus.completed,
      expenseChangeRate: previous == 0
          ? null
          : (current - previous) / previous * 100,
    );
  }

  Future<AiAnalysis> analyzeAgain(String ownerId, DateTime month) =>
      analyze(ownerId, month);

  // 예산

  Budget _makeBudget(Map<String, dynamic> record, List<Transaction> entries) {
    final categoryId = record['categoryId'] as String?;
    final category = _findTag(categoryId);
    final spent = _sum(entries, TxType.expense, categoryId: categoryId);
    return Budget.fromJson({
      ...record,
      'categoryName': category?.name,
      'categoryIcon': category?.icon,
      'categoryColor': category?.color,
      'spentAmount': spent,
    });
  }

  Future<List<Budget>> _monthBudgets(
    String ownerId,
    DateTime month,
    List<Transaction> entries,
  ) async {
    final monthKey = monthText(month);
    final records = await _userRows(RecordCollection.budgets, ownerId);
    final budgets = records
        .where((record) => record['targetMonth'] == monthKey)
        .map((record) => _makeBudget(record, entries));
    return _sorted(
      budgets,
      (a, b) => (a.categoryName ?? '').compareTo(b.categoryName ?? ''),
    );
  }

  Future<List<Budget>> budgets(String ownerId, DateTime month) async {
    final entries = await getEntries(ownerId, month);
    return _monthBudgets(ownerId, month, entries);
  }

  Future<Budget> _saveBudget(String id, BudgetInput input) async {
    final entries = await getEntries(input.ownerId, input.month);
    final record = {...input.toJson(), 'id': id};
    await _storage.saveRow(RecordCollection.budgets, id, record);
    return _makeBudget(record, entries);
  }

  Future<Budget> addBudget(BudgetInput input) {
    // 같은 사용자의 같은 월,카테고리 예산은 하나의 ID
    final month = monthText(input.month);
    final category = input.categoryId ?? 'total';
    final budgetId = '${input.ownerId}.$month.$category';
    return _saveBudget(budgetId, input);
  }

  Future<Budget> editBudget(String budgetId, BudgetInput input) =>
      _saveBudget(budgetId, input);

  Future<void> removeBudget(String ownerId, String budgetId) =>
      _storage.removeRow(RecordCollection.budgets, budgetId);

  // 고정지출

  FixedExpense _makeFixed(Map<String, dynamic> record, DateTime today) {
    final savedExpense = FixedExpense.fromJson(record);
    final category = _findTag(savedExpense.categoryId);
    // 조회 결과에 다음 결제일을 계산
    return FixedExpense.fromJson({
      ...record,
      'categoryName': category?.name,
      if (savedExpense.active)
        'upcomingPaymentDate': dateText(savedExpense.nextPay(today)),
    });
  }

  Future<List<FixedExpense>> fixedList(String ownerId) async {
    final today = DateTime.now();
    final records = await _userRows(RecordCollection.fixed, ownerId);
    final expenses = records.map((record) => _makeFixed(record, today));
    final noPaymentDate = DateTime(9999);
    return _sorted(
      expenses,
      (a, b) => (a.upcomingDate ?? noPaymentDate).compareTo(
        b.upcomingDate ?? noPaymentDate,
      ),
    );
  }

  Future<int> fixedCost(String ownerId, DateTime month) async {
    final expenses = await fixedList(ownerId);
    var total = 0;
    for (final expense in expenses) {
      total += expense.monthCost(month);
    }
    return total;
  }

  Future<FixedExpense> _saveFixed(String id, FixedExpenseInput input) async {
    final record = {...input.toJson(), 'id': id};
    final expense = _makeFixed(record, DateTime.now());
    await _storage.saveRow(RecordCollection.fixed, id, record);
    return expense;
  }

  Future<FixedExpense> addFixed(FixedExpenseInput input) =>
      _saveFixed(_newId(), input);

  Future<FixedExpense> editFixed(String id, FixedExpenseInput input) =>
      _saveFixed(id, input);

  Future<void> removeFixed(String ownerId, String id) =>
      _storage.removeRow(RecordCollection.fixed, id);
}

class _ExpenseComparison {
  const _ExpenseComparison({required this.current, required this.previous});

  final List<Transaction> current;
  final List<Transaction> previous;
}
