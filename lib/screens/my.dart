import 'package:flutter/material.dart';

import '../api/storage.dart';
import '../api/local_api.dart';
import '../models/finance.dart';
import '../models/models.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/thousands.dart';
import '../widgets/extras.dart';
import '../widgets/widgets.dart';

// 마이페이지
// 고정지출 관리와 월 합계
class MyScreen extends StatefulWidget {
  const MyScreen({
    super.key,
    required this.api,
    required this.user,
    this.refreshToken = 0,
    this.today,
  });

  final LocalMoneoApi api;
  final AppUser user;
  final int refreshToken;

  // 테스트용 오늘 날짜
  final DateTime? today;

  @override
  State<MyScreen> createState() => _MyScreenState();
}

class _MyScreenState extends State<MyScreen> {
  late final DateTime _today = dateOnly(widget.today ?? DateTime.now());
  late final DateTime _month = DateTime(_today.year, _today.month);

  List<Budget> _budgets = [];
  List<FixedExpense> _fixed = [];
  int _fixedTotal = 0;
  List<Category> _categories = [];
  bool _loading = true;
  bool _loaded = false;
  String? _error;

  String get _uid => widget.user.id;

  Budget? get _total {
    for (final budget in _budgets) {
      if (budget.isTotal) {
        return budget;
      }
    }
    return null;
  }

  List<Budget> get _categoryBudgets {
    final categoryBudgets = <Budget>[];
    for (final budget in _budgets) {
      if (!budget.isTotal) {
        categoryBudgets.add(budget);
      }
    }
    return categoryBudgets;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(MyScreen old) {
    super.didUpdateWidget(old);
    if (old.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.api.budgets(_uid, _month),
        widget.api.fixedList(_uid),
        widget.api.fixedCost(_uid, _month),
        widget.api.categories(type: TxType.expense),
      ]);
      if (!mounted) return;
      setState(() {
        _budgets = results[0] as List<Budget>;
        _fixed = results[1] as List<FixedExpense>;
        _fixedTotal = results[2] as int;
        _categories = results[3] as List<Category>;
        _loaded = true;
      });
    } on LocalDataException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String message) {
    final snackBar = SnackBar(content: Text(message));
    ScaffoldMessenger.of(context).showSnackBar(snackBar);
  }

  // 예산

  Future<void> _editBudget({Budget? budget, bool categoryMode = false}) async {
    final saved = await openSheet<String>(
      context,
      title: budget == null ? '예산 설정' : '예산 수정',
      builder: (_) {
        return _BudgetSheet(
          api: widget.api,
          ownerId: _uid,
          month: _month,
          categories: _categories,
          budgets: _budgets,
          editing: budget,
          categoryMode: categoryMode || (budget != null && !budget.isTotal),
        );
      },
    );
    if (saved == null || !mounted) return;
    _toast(saved);
    _load();
  }

  // 고정지출

  Future<void> _editFixed([FixedExpense? item]) async {
    final saved = await openSheet<String>(
      context,
      title: item == null ? '고정지출 등록' : '고정지출 수정',
      builder: (_) {
        return _FixedSheet(
          api: widget.api,
          ownerId: _uid,
          categories: _categories,
          editing: item,
        );
      },
    );
    if (saved == null || !mounted) return;
    _toast(saved);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const MoneoAppBar(title: '마이페이지'),
      body: RefreshIndicator(
        color: MoneoColors.primary,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _ProfileCard(user: widget.user, today: _today),
            const SizedBox(height: 16),
            if (!_loaded)
              LoadState(error: _loading ? null : _error, onRetry: _load)
            else ...[
              _budgetCard(),
              const SizedBox(height: 16),
              _fixedCard(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _budgetCard() {
    final total = _total;
    return MoneoCard(
      key: const Key('budgetCard'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          CardHeader(
            title: '${_month.month}월 예산',
            trailing: total == null
                ? null
                : MoneoLink(
                    label: '수정',
                    onTap: () => _editBudget(budget: total),
                  ),
          ),
          if (total != null) ...[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '월 총예산',
                  style: MoneoText.c12.copyWith(color: MoneoColors.t70),
                ),
                Text(
                  won(total.budgetAmount),
                  style: MoneoText.a28.copyWith(color: MoneoColors.wine),
                ),
              ],
            ),
            MoneoProgressBar(value: total.usage),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '사용 ${won(total.spentAmount)} (${(total.usage * 100).toStringAsFixed(1)}%)',
                    style: MoneoText.c12b,
                  ),
                ),
                Text(
                  total.exceeded
                      ? '초과 ${won(-total.remaining)}'
                      : '남음 ${won(total.remaining)}',
                  style: MoneoText.c12.copyWith(
                    color: total.exceeded
                        ? MoneoColors.primary
                        : MoneoColors.t70,
                  ),
                ),
              ],
            ),
          ],
          if (_categoryBudgets.isNotEmpty) ...[
            const MoneoDivider(),
            const Text('카테고리별 예산', style: MoneoText.b14b),
            for (final budget in _categoryBudgets)
              _CategoryBudgetRow(
                b: budget,
                onTap: () => _editBudget(budget: budget),
              ),
          ],
          MoneoButton(
            key: const Key('budgetSetButton'),
            label: '예산 설정하기',
            type: MoneoButtonType.secondary,
            onPressed: () => _editBudget(),
          ),
        ],
      ),
    );
  }

  Widget _fixedCard() {
    final active = <FixedExpense>[];
    for (final expense in _fixed) {
      if (expense.active) {
        active.add(expense);
      }
    }
    return MoneoCard(
      key: const Key('fixedCard'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          CardHeader(
            title: '고정지출 · 정기결제',
            trailing: Text(
              '${active.length}건',
              style: MoneoText.c12.copyWith(color: MoneoColors.t70),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0x2E7DB6DA),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Expanded(child: Text('월 합계', style: MoneoText.b14)),
                Text(
                  won(_fixedTotal),
                  key: const Key('fixedTotal'),
                  style: MoneoText.t20.copyWith(color: MoneoColors.wine),
                ),
              ],
            ),
          ),
          for (final f in _fixed)
            _FixedRow(item: f, onEdit: () => _editFixed(f)),
          MoneoButton(
            key: const Key('fixedAddButton'),
            label: '+ 고정지출 등록',
            type: MoneoButtonType.secondary,
            onPressed: () => _editFixed(),
          ),
        ],
      ),
    );
  }
}

/// 사용자 이름, 가계부를 기록한 기간 표시카드.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.user, required this.today});

  final AppUser user;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final since = user.createdAt;
    final days = since == null
        ? null
        : today.difference(dateOnly(since)).inDays + 1;
    return MoneoCard(
      style: MoneoCardStyle.wine,
      child: Row(
        spacing: 12,
        children: [
          const IconCircle(
            icon: Icons.person_outline,
            background: Color(0x26FFFFFF),
            color: Colors.white,
            size: 48,
            iconSize: 24,
          ),
          Expanded(child: Text(user.name, style: MoneoText.b16b)),
          if (days != null) MoneoPill('기록 $days일째'),
        ],
      ),
    );
  }
}

// 카테고리 예산 한 줄
class _CategoryBudgetRow extends StatelessWidget {
  const _CategoryBudgetRow({required this.b, required this.onTap});

  final Budget b;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Row(
              spacing: 8,
              children: [
                CategoryCircle(
                  icon: b.categoryIcon,
                  color: b.categoryColor,
                  size: 32,
                  iconSize: 16,
                ),
                Expanded(
                  child: Text(b.categoryName ?? '', style: MoneoText.b14),
                ),
                Text(
                  '${comma(b.spentAmount)} / ${won(b.budgetAmount)}',
                  style: MoneoText.c12b,
                ),
              ],
            ),
            MoneoProgressBar(
              value: b.usage,
              color: b.exceeded
                  ? MoneoColors.primary
                  : hexColor(b.categoryColor),
            ),
            if (b.exceeded)
              MoneoErrorText('예산 초과 · ${won(-b.remaining)} 더 사용했어요')
            else
              Text(
                '${(b.usage * 100).round()}% 사용 · ${won(b.remaining)} 남음',
                style: MoneoText.c12.copyWith(color: MoneoColors.t70),
              ),
          ],
        ),
      ),
    );
  }
}

// 고정지출 한 줄
class _FixedRow extends StatelessWidget {
  const _FixedRow({required this.item, required this.onEdit});

  final FixedExpense item;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final style = fixedStyle(item.name);
    final details = [item.scheduleLabel];
    final categoryName = item.categoryName;
    if (categoryName != null) {
      details.add(categoryName);
    }
    if (!item.active) {
      details.add('사용 안 함');
    }
    return Opacity(
      opacity: item.active ? 1 : .5,
      child: Row(
        spacing: 12,
        children: [
          IconCircle(
            icon: style.icon,
            background: style.background,
            color: style.color,
            size: 40,
            iconSize: 20,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: MoneoText.b14b),
                Text(
                  details.join(' · '),
                  style: MoneoText.c12.copyWith(color: MoneoColors.t70),
                ),
              ],
            ),
          ),
          Text(
            won(item.amount),
            style: MoneoText.b14b.copyWith(color: MoneoColors.wine),
          ),
          MoneoIconButton(
            icon: Icons.edit_outlined,
            tooltip: '${item.name} 수정',
            color: MoneoColors.t70,
            onPressed: onEdit,
          ),
        ],
      ),
    );
  }
}

// 입력 시트

// 금액 입력칸 공통
MoneoField _amountField({
  required String label,
  required TextEditingController controller,
  required String? error,
  Key? key,
  String hint = '금액을 입력하세요',
}) {
  return MoneoField(
    label: label,
    fieldKey: key,
    controller: controller,
    hint: hint,
    error: error,
    keyboardType: TextInputType.number,
    inputFormatters: [ThousandsFormatter()],
  );
}

// 예산 등록, 수정
class _BudgetSheet extends StatefulWidget {
  const _BudgetSheet({
    required this.api,
    required this.ownerId,
    required this.month,
    required this.categories,
    required this.budgets,
    required this.editing,
    required this.categoryMode,
  });

  final LocalMoneoApi api;
  final String ownerId;
  final DateTime month;
  final List<Category> categories;
  final List<Budget> budgets;
  final Budget? editing;
  final bool categoryMode;

  @override
  State<_BudgetSheet> createState() => _BudgetSheetState();
}

class _BudgetSheetState extends State<_BudgetSheet> {
  late bool _byCategory = widget.categoryMode;
  late String? _categoryId = widget.editing?.categoryId;
  late DateTime _month = widget.month;
  late final _amount = TextEditingController(
    text: widget.editing == null ? '' : comma(widget.editing!.budgetAmount),
  );
  String? _amountError;
  String? _categoryError;
  String? _saveError;
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  // 같은 월·카테고리 예산이 이미 존재 수정, 없음 새로 등록
  Future<void> _save() async {
    final amount = parseAmount(_amount.text);
    setState(() {
      _amountError = null;
      if (amount == null || amount <= 0) {
        _amountError = '0보다 큰 금액을 입력해 주세요.';
      }
      _categoryError = null;
      if (_byCategory && _categoryId == null) {
        _categoryError = '카테고리를 선택해 주세요.';
      }
      _saveError = null;
    });
    if (_amountError != null || _categoryError != null) return;
    setState(() => _saving = true);
    try {
      String? categoryId;
      if (_byCategory) {
        categoryId = _categoryId;
      }
      final input = BudgetInput(
        ownerId: widget.ownerId,
        month: _month,
        amount: amount!,
        categoryId: categoryId,
      );
      List<Budget> monthBudgets = widget.budgets;
      if (_month != widget.month) {
        monthBudgets = await widget.api.budgets(widget.ownerId, _month);
      }
      Budget? existing = widget.editing;
      if (existing == null) {
        for (final budget in monthBudgets) {
          if (budget.categoryId == categoryId) {
            existing = budget;
            break;
          }
        }
      }
      if (existing != null) {
        await widget.api.editBudget(existing.id, input);
      } else {
        await widget.api.addBudget(input);
      }
      if (mounted) Navigator.pop(context, '예산을 저장했어요.');
    } on LocalDataException catch (e) {
      if (mounted) setState(() => _saveError = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final budget = widget.editing!;
    final budgetName = budget.isTotal ? '월 총예산' : budget.categoryName;
    final ok = await askConfirm(
      context,
      icon: Icons.delete_outline,
      title: '$budgetName 예산을 삭제할까요?',
      message: '삭제하면 이번 달 사용률과 초과 안내에서 빠집니다.',
      cancelLabel: '취소',
      confirmLabel: '삭제',
    );
    if (!ok || !mounted) return;
    try {
      await widget.api.removeBudget(widget.ownerId, budget.id);
      if (mounted) Navigator.pop(context, '예산을 삭제했어요.');
    } on LocalDataException catch (e) {
      if (mounted) setState(() => _saveError = e.message);
    }
  }

  Future<void> _pickMonth() async {
    final next = DateTime(widget.month.year, widget.month.month + 1);
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: Colors.white,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final month in [widget.month, next])
                ListTile(
                  title: Text(monthLabel(month)),
                  trailing: month == _month
                      ? const Icon(Icons.check, color: MoneoColors.primary)
                      : null,
                  onTap: () => Navigator.pop(ctx, month),
                ),
            ],
          ),
        );
      },
    );
    if (picked != null) setState(() => _month = picked);
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.editing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        if (editing == null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              const Text('예산 구분', style: MoneoText.b14b),
              MoneoChips(
                fill: true,
                children: [
                  MoneoChip(
                    label: '월 총예산',
                    selected: !_byCategory,
                    onTap: () {
                      setState(() {
                        _byCategory = false;
                      });
                    },
                  ),
                  MoneoChip(
                    key: const Key('budgetByCategory'),
                    label: '카테고리별',
                    selected: _byCategory,
                    onTap: () {
                      setState(() {
                        _byCategory = true;
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
        if (_byCategory && editing == null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              const Text('카테고리', style: MoneoText.b14b),
              MoneoChips(
                children: [
                  for (final category in widget.categories)
                    MoneoChip(
                      label: category.name,
                      icon: tagIcon(category.icon),
                      iconColor: tagColors(category.color).foreground,
                      selected: _categoryId == category.id,
                      onTap: () {
                        setState(() {
                          _categoryId = category.id;
                        });
                      },
                    ),
                ],
              ),
              if (_categoryError != null) MoneoErrorText(_categoryError!),
            ],
          ),
        if (editing != null && !editing.isTotal)
          Row(
            spacing: 8,
            children: [
              CategoryCircle(
                icon: editing.categoryIcon,
                color: editing.categoryColor,
                size: 32,
                iconSize: 16,
              ),
              Text('${editing.categoryName} 예산', style: MoneoText.b16b),
            ],
          ),
        MoneoSelectBox(
          label: '목표 월',
          value: monthLabel(_month),
          icon: Icons.calendar_today_outlined,
          onTap: editing == null ? _pickMonth : () {},
        ),
        _amountField(
          label: '예산 금액',
          key: const Key('budgetAmountField'),
          controller: _amount,
          error: _amountError,
        ),
        if (_saveError != null) MoneoErrorText(_saveError!),
        MoneoButtons(
          children: [
            if (editing != null)
              MoneoButton(
                label: '삭제',
                type: MoneoButtonType.secondary,
                onPressed: _delete,
              )
            else
              MoneoButton(
                label: '취소',
                type: MoneoButtonType.secondary,
                onPressed: () => Navigator.pop(context),
              ),
            MoneoButton(
              key: const Key('budgetSaveButton'),
              label: editing == null ? '저장하기' : '수정 완료',
              loading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ],
    );
  }
}

// 고정지출 등록/수정/삭제
class _FixedSheet extends StatefulWidget {
  const _FixedSheet({
    required this.api,
    required this.ownerId,
    required this.categories,
    required this.editing,
  });

  final LocalMoneoApi api;
  final String ownerId;
  final List<Category> categories;
  final FixedExpense? editing;

  @override
  State<_FixedSheet> createState() => _FixedSheetState();
}

class _FixedSheetState extends State<_FixedSheet> {
  late final _name = TextEditingController(text: widget.editing?.name ?? '');
  late final _amount = TextEditingController(
    text: widget.editing == null ? '' : comma(widget.editing!.amount),
  );
  late PaymentCycle _cycle = widget.editing?.cycle ?? PaymentCycle.monthly;
  late int? _day = widget.editing?.paymentDay;
  late int? _monthOfYear = widget.editing?.paymentMonth;
  late String? _categoryId = widget.editing?.categoryId;

  String? _nameError;
  String? _amountError;
  String? _dayError;
  String? _saveError;
  bool _saving = false;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  String get _dayLabel {
    final paymentDay = _day;
    if (paymentDay == null) {
      return '결제일을 선택하세요';
    }
    switch (_cycle) {
      case PaymentCycle.weekly:
        final weekday = _weekdays[paymentDay - 1];
        return '매주 $weekday요일';
      case PaymentCycle.monthly:
        return '매월 $paymentDay일';
      case PaymentCycle.yearly:
        if (_monthOfYear == null) {
          return '결제 월을 선택하세요';
        }
        return '매년 $_monthOfYear월 $paymentDay일';
    }
  }

  Future<int?> _pickNumber(
    String title,
    int from,
    int to,
    String Function(int) label,
  ) {
    return showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.white,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Text(title, style: MoneoText.b16b),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (int n = from; n <= to; n++)
                      MoneoChip(
                        label: label(n),
                        selected: false,
                        onTap: () => Navigator.pop(ctx, n),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickDay() async {
    switch (_cycle) {
      case PaymentCycle.weekly:
        final weekday = await _pickNumber(
          '결제 요일',
          1,
          7,
          (number) => _weekdays[number - 1],
        );
        if (weekday != null) setState(() => _day = weekday);
      case PaymentCycle.monthly:
        final day = await _pickNumber('결제일', 1, 31, (number) => '$number');
        if (day != null) setState(() => _day = day);
      case PaymentCycle.yearly:
        final month = await _pickNumber('결제 월', 1, 12, (number) => '$number월');
        if (month == null || !mounted) return;
        final day = await _pickNumber('결제일', 1, 31, (number) => '$number');
        if (day != null) {
          setState(() {
            _monthOfYear = month;
            _day = day;
          });
        }
    }
  }

  Future<void> _save() async {
    final amount = parseAmount(_amount.text);
    setState(() {
      _nameError = null;
      if (_name.text.trim().isEmpty) {
        _nameError = '항목명을 입력해 주세요.';
      }
      _amountError = null;
      if (amount == null || amount <= 0) {
        _amountError = '0보다 큰 금액을 입력해 주세요.';
      }
      _dayError = null;
      final missingYearlyMonth =
          _cycle == PaymentCycle.yearly && _monthOfYear == null;
      if (_day == null || missingYearlyMonth) {
        _dayError = '결제 예정일을 선택해 주세요.';
      }
      _saveError = null;
    });
    if (_nameError != null || _amountError != null || _dayError != null) return;
    setState(() => _saving = true);
    try {
      final input = FixedExpenseInput(
        ownerId: widget.ownerId,
        name: _name.text,
        amount: amount!,
        cycle: _cycle,
        paymentDay: _day!,
        paymentMonth: _monthOfYear,
        categoryId: _categoryId,
      );
      if (widget.editing == null) {
        await widget.api.addFixed(input);
      } else {
        await widget.api.editFixed(widget.editing!.id, input);
      }
      if (mounted) {
        Navigator.pop(
          context,
          widget.editing == null ? '고정지출을 등록했어요.' : '고정지출을 수정했어요.',
        );
      }
    } on LocalDataException catch (e) {
      if (mounted) setState(() => _saveError = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // 삭제 확인
  Future<void> _delete() async {
    final f = widget.editing!;
    final ok = await askConfirm(
      context,
      icon: Icons.delete_outline,
      title: '${f.name} 고정지출을 삭제할까요?',
      message: '삭제하면 월별 고정지출 합계에서 제외됩니다.',
      cancelLabel: '취소',
      confirmLabel: '삭제',
    );
    if (!ok || !mounted) return;
    try {
      await widget.api.removeFixed(widget.ownerId, f.id);
      if (mounted) Navigator.pop(context, '고정지출을 삭제했어요.');
    } on LocalDataException catch (e) {
      if (mounted) setState(() => _saveError = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.editing != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        MoneoField(
          label: '항목명',
          fieldKey: const Key('fixedNameField'),
          controller: _name,
          hint: '예: 넷플릭스',
          error: _nameError,
          maxLength: 100,
        ),
        _amountField(
          label: '결제 금액',
          key: const Key('fixedAmountField'),
          controller: _amount,
          error: _amountError,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            const Text('결제 주기', style: MoneoText.b14b),
            MoneoChips(
              fill: true,
              children: [
                for (final cycle in PaymentCycle.values)
                  MoneoChip(
                    label: cycle.label,
                    selected: _cycle == cycle,
                    onTap: () {
                      setState(() {
                        if (_cycle != cycle) {
                          _day = null;
                        }
                        _cycle = cycle;
                      });
                    },
                  ),
              ],
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            MoneoSelectBox(
              boxKey: const Key('fixedDayBox'),
              label: '결제 예정일',
              value: _dayLabel,
              icon: Icons.calendar_today_outlined,
              onTap: _pickDay,
            ),
            if (_dayError != null) MoneoErrorText(_dayError!),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            const Text('카테고리 (선택)', style: MoneoText.b14b),
            MoneoChips(
              children: [
                for (final category in widget.categories)
                  MoneoChip(
                    label: category.name,
                    selected: _categoryId == category.id,
                    onTap: () {
                      setState(() {
                        if (_categoryId == category.id) {
                          _categoryId = null;
                        } else {
                          _categoryId = category.id;
                        }
                      });
                    },
                  ),
              ],
            ),
          ],
        ),
        if (_saveError != null) MoneoErrorText(_saveError!),
        MoneoButtons(
          children: [
            if (editing)
              MoneoButton(
                key: const Key('fixedDeleteButton'),
                label: '삭제',
                type: MoneoButtonType.secondary,
                onPressed: _delete,
              )
            else
              MoneoButton(
                label: '취소',
                type: MoneoButtonType.secondary,
                onPressed: () => Navigator.pop(context),
              ),
            MoneoButton(
              key: const Key('fixedSaveButton'),
              label: editing ? '수정 완료' : '등록하기',
              loading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ],
    );
  }
}