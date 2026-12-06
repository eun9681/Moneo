import 'package:flutter/material.dart';

import '../api/storage.dart';
import '../api/local_api.dart';
import '../models/finance.dart';
import '../models/models.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/extras.dart';
import '../widgets/widgets.dart';

// 홈화면
class HomeScreen extends StatefulWidget {
  const HomeScreen({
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
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final DateTime _today = dateOnly(widget.today ?? DateTime.now());
  late final DateTime _month = DateTime(_today.year, _today.month);
  late DateTime _selected = _today;

  MonthlySummary? _summary;
  List<DailyExpense> _week = [];
  List<Transaction> _dayItems = [];
  bool _loading = true;
  String? _error;

  String get _uid => widget.user.id;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(HomeScreen old) {
    super.didUpdateWidget(old);
    if (old.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summary = await widget.api.summary(_uid, _month);
      await _loadWeek();
      if (!mounted) return;
      setState(() {
        _summary = summary;
      });
    } on LocalDataException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadWeek() async {
    final results = await Future.wait([
      widget.api.weekly(_uid, _selected),
      widget.api.dayEntries(_uid, _selected),
    ]);
    if (!mounted) return;
    final dailyEntries = results[1] as List<Transaction>;
    final dailyExpenses = <Transaction>[];
    for (final entry in dailyEntries) {
      if (entry.type == TxType.expense) {
        dailyExpenses.add(entry);
      }
    }
    setState(() {
      _week = results[0] as List<DailyExpense>;
      _dayItems = dailyExpenses;
    });
  }

  Future<void> _select(DateTime day) async {
    setState(() => _selected = day);
    try {
      await _loadWeek();
    } on LocalDataException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MoneoAppBar(
        titleWidget: Image.asset(
          'assets/images/moneo_logo.webp',
          key: const Key('homeLogo'),
          height: 48,
          semanticLabel: 'MONEO',
          color: MoneoColors.background,
          colorBlendMode: BlendMode.multiply,
        ),
      ),
      body: RefreshIndicator(
        color: MoneoColors.primary,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (_summary == null)
              LoadState(error: _loading ? null : _error, onRetry: _load)
            else ...[
              _MonthCard(month: _month, today: _today, summary: _summary!),
              const SizedBox(height: 16),
              _WeekCard(
                today: _today,
                selected: _selected,
                week: _week,
                items: _dayItems,
                onSelect: _select,
                onPrevWeek: () =>
                    _select(_selected.subtract(const Duration(days: 7))),
                onNextWeek: () =>
                    _select(_selected.add(const Duration(days: 7))),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// 홈 상단 카드
class _MonthCard extends StatelessWidget {
  const _MonthCard({
    required this.month,
    required this.today,
    required this.summary,
  });

  final DateTime month;
  final DateTime today;
  final MonthlySummary summary;

  @override
  Widget build(BuildContext context) {
    final lastDay = DateTime(month.year, month.month + 1, 0);
    final daysUntilMonthEnd = lastDay.difference(today).inDays;
    final budget = summary.totalBudget;
    final remaining = summary.remainingBudget;
    final usagePercent = summary.budgetUsageRate ?? 0;
    final usageText = usagePercent.toStringAsFixed(1);
    String remainingText = '예산 없음';
    Color remainingColor = Colors.white;
    if (remaining != null) {
      remainingText = won(remaining);
      if (remaining < 0) {
        remainingColor = const Color(0xFFFFB3C7);
      }
    }
    Color progressColor = MoneoColors.sky;
    String budgetStatus = '예산 사용률 $usageText%';
    if (summary.budgetExceeded) {
      progressColor = const Color(0xFFFFB3C7);
      budgetStatus = '예산 초과 · $usageText%';
    }
    Widget totalTile(
      String label,
      String value,
      Color color, {
      Color labelColor = MoneoColors.white75,
    }) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0x1AFFFFFF),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: MoneoText.c12.copyWith(color: labelColor)),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: MoneoText.b16b.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return MoneoCard(
      style: MoneoCardStyle.wine,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${month.month}월 총지출',
                  style: MoneoText.b14.copyWith(color: MoneoColors.white75),
                ),
              ),
              MoneoPill(
                'D-$daysUntilMonthEnd',
              ),
            ],
          ),
          Text(
            won(summary.totalExpense),
            key: const Key('homeTotalExpense'),
            style: MoneoText.a28.copyWith(fontSize: 30, color: Colors.white),
          ),
          Row(
            spacing: 12,
            children: [
              totalTile(
                '총수입',
                won(summary.totalIncome),
                Colors.white,
                labelColor: Colors.white,
              ),
              totalTile('남은 예산', remainingText, remainingColor),
            ],
          ),
          if (budget != null) ...[
            MoneoProgressBar(
              value: usagePercent / 100,
              color: progressColor,
              onDark: true,
            ),
            Row(
              children: [
                Expanded(child: Text(budgetStatus, style: MoneoText.c12b)),
                Text(
                  '예산 ${won(budget)}',
                  style: MoneoText.c12.copyWith(color: MoneoColors.white75),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// 주간 달력 카드
class _WeekCard extends StatelessWidget {
  const _WeekCard({
    required this.today,
    required this.selected,
    required this.week,
    required this.items,
    required this.onSelect,
    required this.onPrevWeek,
    required this.onNextWeek,
  });

  final DateTime today;
  final DateTime selected;
  final List<DailyExpense> week;
  final List<Transaction> items;
  final ValueChanged<DateTime> onSelect;
  final VoidCallback onPrevWeek;
  final VoidCallback onNextWeek;

  static const _w = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  Widget build(BuildContext context) {
    final monday = selected.subtract(Duration(days: selected.weekday - 1));
    final sunday = monday.add(const Duration(days: 6));
    int total = 0;
    for (final entry in items) {
      total += entry.amount;
    }
    List<DailyExpense> days = week;
    if (week.isEmpty) {
      days = <DailyExpense>[];
      for (int offset = 0; offset < 7; offset++) {
        final day = monday.add(Duration(days: offset));
        days.add(DailyExpense(date: day, total: 0));
      }
    }
    return MoneoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            children: [
              MoneoIconButton(
                icon: Icons.chevron_left,
                tooltip: '이전 주',
                onPressed: onPrevWeek,
              ),
              Expanded(
                child: Text(
                  '${shortDate(monday)} – ${shortDate(sunday)}',
                  textAlign: TextAlign.center,
                  style: MoneoText.b14b,
                ),
              ),
              MoneoIconButton(
                icon: Icons.chevron_right,
                tooltip: '다음 주',
                onPressed: onNextWeek,
              ),
            ],
          ),
          Row(
            children: [
              for (final dailyExpense in days)
                Expanded(
                  child: _DayCell(
                    label: _w[dailyExpense.date.weekday - 1],
                    day: dailyExpense.date.day,
                    amount: dailyExpense.total,
                    selected: dateOnly(dailyExpense.date) == selected,
                    today: dateOnly(dailyExpense.date) == today,
                    onTap: () => onSelect(dateOnly(dailyExpense.date)),
                  ),
                ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 12,
            children: [
              Row(
                spacing: 4,
                children: [
                  const ColorDot(color: MoneoColors.primary, size: 8),
                  Text(
                    '선택한 날짜',
                    style: MoneoText.c12.copyWith(color: MoneoColors.t70),
                  ),
                ],
              ),
              Row(
                spacing: 4,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: MoneoColors.sky, width: 2),
                    ),
                  ),
                  Text(
                    '오늘',
                    style: MoneoText.c12.copyWith(color: MoneoColors.t70),
                  ),
                ],
              ),
            ],
          ),
          const MoneoDivider(),
          Row(
            children: [
              Expanded(
                child: Text(
                  items.isEmpty
                      ? dayLabel(selected)
                      : '${dayLabel(selected)} 지출 ${items.length}건',
                  style: MoneoText.b14b,
                ),
              ),
              Text(
                won(total),
                style: MoneoText.b14b.copyWith(color: MoneoColors.wine),
              ),
            ],
          ),
          if (items.isEmpty)
            Container(
              key: const Key('emptyDay'),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0x2E7DB6DA),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                spacing: 8,
                children: [
                  const Icon(
                    Icons.inbox_outlined,
                    size: 32,
                    color: MoneoColors.navy,
                  ),
                  const Text('이 날짜에는 지출 내역이 없습니다.', style: MoneoText.b14b),
                ],
              ),
            )
          else
            for (final entry in items) TransactionTile(tx: entry, tinted: true),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.label,
    required this.day,
    required this.amount,
    required this.selected,
    required this.today,
    required this.onTap,
  });

  final String label;
  final int day;
  final int amount;
  final bool selected;
  final bool today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$day일 ${amount > 0 ? '지출 ${won(amount)}' : '지출 없음'}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            spacing: 4,
            children: [
              Text(
                label,
                style: MoneoText.c12.copyWith(color: MoneoColors.t70),
              ),
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? MoneoColors.primary : null,
                  border: today && !selected
                      ? Border.all(color: MoneoColors.sky, width: 2)
                      : null,
                ),
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected || today
                        ? FontWeight.w700
                        : FontWeight.w400,
                    color: selected ? Colors.white : MoneoColors.navy,
                  ),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  amount > 0 ? manwon(amount) : '-',
                  style: amount > 0
                      ? MoneoText.c12b.copyWith(color: MoneoColors.navy)
                      : MoneoText.c12.copyWith(color: MoneoColors.t70),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
