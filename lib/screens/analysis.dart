import 'package:flutter/material.dart';

import '../api/storage.dart';
import '../api/local_api.dart';
import '../models/finance.dart';
import '../models/models.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/charts.dart';
import '../widgets/extras.dart';
import '../widgets/widgets.dart';

// 소비 분석
class AnalysisScreen extends StatefulWidget {
  const AnalysisScreen({
    super.key,
    required this.api,
    required this.user,
    this.refreshToken = 0,
    this.onNavigate,
    this.initialMonth,
  });

  final LocalMoneoApi api;
  final AppUser user;
  final int refreshToken;
  final ValueChanged<String>? onNavigate;
  final DateTime? initialMonth;

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  late DateTime _month;
  List<CategoryTotal> _cats = [];
  List<MonthlyTrend> _trend = [];
  bool _loading = true;
  String? _error;

  AiAnalysis? _ai;
  bool _aiLoading = false;
  String? _aiError;

  int? _selected;
  List<Transaction> _detail = [];
  bool _detailAll = false;

  String get _uid => widget.user.id;

  /// 이번 달을 보고 있으면 지난달의 같은 기간과 비교합니다.
  bool get _inProgress {
    final now = DateTime.now();
    return now.year == _month.year && now.month == _month.month;
  }

  @override
  void initState() {
    super.initState();
    final initialMonth = widget.initialMonth ?? DateTime.now();
    _month = DateTime(initialMonth.year, initialMonth.month);
    _load();
  }

  @override
  void didUpdateWidget(AnalysisScreen old) {
    super.didUpdateWidget(old);
    if (old.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _selected = null;
      _detail = [];
    });
    try {
      final results = await Future.wait([
        widget.api.tagTotals(_uid, _month),
        widget.api.monthTotals(_uid, _month),
      ]);
      if (!mounted) return;
      setState(() {
        _cats = results[0] as List<CategoryTotal>;
        _trend = results[1] as List<MonthlyTrend>;
      });
    } on LocalDataException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    _loadAi(rerun: false);
  }

  Future<void> _loadAi({required bool rerun}) async {
    setState(() {
      _aiLoading = true;
      _aiError = null;
    });
    try {
      final AiAnalysis analysis;
      if (rerun) {
        analysis = await widget.api.analyzeAgain(_uid, _month);
      } else {
        analysis = await widget.api.analyze(_uid, _month);
      }
      if (mounted) {
        setState(() => _ai = analysis);
      }
    } on LocalDataException catch (e) {
      if (mounted) setState(() => _aiError = e.message);
    } finally {
      if (mounted) setState(() => _aiLoading = false);
    }
  }

  void _moveMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _ai = null;
    });
    _load();
  }

  /// 그래프·범례에서 카테고리 선택 → 금액과 상세 내역 (AC15). 다시 누르면 해제
  Future<void> _select(int index) async {
    if (_selected == index) {
      setState(() => _selected = null);
      return;
    }
    setState(() {
      _selected = index;
      _detail = [];
      _detailAll = false;
    });
    try {
      final list = await widget.api.tagEntries(
        _uid,
        _month,
        _cats[index].categoryId,
      );
      if (mounted && _selected == index) setState(() => _detail = list);
    } on LocalDataException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final analysisCards = _analysisBox();
    return Scaffold(
      appBar: const MoneoAppBar(title: '소비 분석'),
      body: RefreshIndicator(
        color: MoneoColors.primary,
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            MonthBar(
              month: _month,
              onPrev: () => _moveMonth(-1),
              onNext: () => _moveMonth(1),
            ),
            const SizedBox(height: 16),
            if (_loading && _cats.isEmpty && _trend.isEmpty || _error != null)
              LoadState(error: _error, onRetry: _load)
            else ...[
              if (_cats.isEmpty)
                MoneoStateCard(
                  icon: Icons.pie_chart_outline,
                  iconColor: MoneoColors.navy,
                  title: '이번 달 통계 자료가 없습니다.',
                  message: '소비 내역을 등록하면 카테고리별 그래프가 표시돼요.',
                  buttonLabel: '내역 등록하기',
                  onPressed: () => widget.onNavigate?.call('가계부'),
                )
              else
                _DonutCard(cats: _cats, selected: _selected, onSelect: _select),
              if (_selected != null && _selected! < _cats.length) ...[
                const SizedBox(height: 16),
                ..._details(_cats[_selected!]),
              ],
              const SizedBox(height: 16),
              _TrendCard(month: _month, trend: _trend, ai: _ai),
              if (analysisCards.isNotEmpty) ...[
                const SizedBox(height: 16),
                ...analysisCards,
              ],
            ],
          ],
        ),
      ),
    );
  }

  /// S03 · 카테고리 선택 — 와인 카드(금액, 비율·건수·지난달 대비) + 내역 + 전체 보기
  List<Widget> _details(CategoryTotal c) {
    final diff = c.total - c.previousTotal;
    final shown = _detailAll ? _detail : _detail.take(3).toList();
    return [
      MoneoCard(
        key: const Key('categoryDetail'),
        style: MoneoCardStyle.wine,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              spacing: 8,
              children: [
                const ColorDot(color: Colors.white),
                Expanded(
                  child: Text('${c.categoryName} · 선택됨', style: MoneoText.b14b),
                ),
                const Icon(Icons.check, color: Colors.white, size: 20),
              ],
            ),
            Text(
              won(c.total),
              style: MoneoText.a28.copyWith(color: Colors.white),
            ),
            Text(
              '총지출의 ${c.ratio.toStringAsFixed(1)}% · ${c.count}건 · '
              '지난달${_inProgress ? ' 같은 기간' : ''} 대비 '
              '${diff >= 0 ? '+' : '-'}${won(diff.abs())}',
              style: MoneoText.c13.copyWith(color: MoneoColors.white75),
            ),
          ],
        ),
      ),
      for (final entry in shown) ...[
        const SizedBox(height: 8),
        TransactionTile(tx: entry),
      ],
      if (_detail.length > 3 && !_detailAll) ...[
        const SizedBox(height: 16),
        MoneoButton(
          label: '${c.categoryName} 전체 보기',
          type: MoneoButtonType.secondary,
          onPressed: () {
            setState(() {
              _detailAll = true;
            });
          },
        ),
      ],
    ];
  }

  List<Widget> _analysisBox() {
    final analysis = _ai;
    if (analysis == null) {
      if (_aiError != null) {
        return [
          MoneoStateCard(
            icon: Icons.error_outline,
            iconColor: MoneoColors.primary,
            title: '소비 분석에 실패했습니다.',
            message: '잠시 후 다시 시도해 주세요. 기존 통계는 그대로 볼 수 있어요.',
            buttonLabel: '다시 분석하기',
            buttonType: MoneoButtonType.secondary,
            onPressed: () => _loadAi(rerun: true),
          ),
        ];
      }
      return [
        MoneoStateCard(
          icon: Icons.auto_awesome_outlined,
          iconColor: MoneoColors.sky,
          title: '소비 내역을 분석하고 있어요.',
          message: '잠시만 기다려 주세요.',
          loading: true,
        ),
      ];
    }
    if (analysis.status == AnalysisStatus.insufficientData) return [];
    return [
      MoneoButton(
        key: const Key('aiRerun'),
        label: '소비 분석 다시 실행',
        loadingLabel: '분석 중...',
        loading: _aiLoading,
        type: MoneoButtonType.secondary,
        onPressed: () => _loadAi(rerun: true),
      ),
    ];
  }
}

/// 카테고리별 지출 — 도넛 + 범례(점·이름·비율·금액·›)
class _DonutCard extends StatelessWidget {
  const _DonutCard({
    required this.cats,
    required this.selected,
    required this.onSelect,
  });

  final List<CategoryTotal> cats;
  final int? selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    int total = 0;
    final segments = <DonutSegment>[];
    for (final category in cats) {
      total += category.total;
      segments.add(
        DonutSegment(
          value: category.total.toDouble(),
          color: hexColor(category.color),
        ),
      );
    }
    return MoneoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          const Text('카테고리별 지출', style: MoneoText.b16b),
          Center(
            child: DonutChart(
              key: const Key('donut'),
              segments: segments,
              selected: selected,
              onTap: onSelect,
              center: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '총지출',
                    style: MoneoText.c12.copyWith(color: MoneoColors.t70),
                  ),
                  Text(
                    won(total),
                    style: MoneoText.b16b.copyWith(color: MoneoColors.wine),
                  ),
                ],
              ),
            ),
          ),
          Column(
            children: [
              for (int i = 0; i < cats.length; i++)
                InkWell(
                  key: Key('legend_${cats[i].categoryName}'),
                  onTap: () => onSelect(i),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 4,
                    ),
                    decoration: selected == i
                        ? BoxDecoration(
                            color: const Color(0x0A880034),
                            borderRadius: BorderRadius.circular(8),
                          )
                        : null,
                    child: Row(
                      spacing: 8,
                      children: [
                        ColorDot(color: hexColor(cats[i].color)),
                        Expanded(
                          child: Text(
                            cats[i].categoryName,
                            style: selected == i
                                ? MoneoText.b14b
                                : MoneoText.b14,
                          ),
                        ),
                        Text(
                          '${cats[i].ratio.toStringAsFixed(1)}%',
                          style: MoneoText.c12.copyWith(color: MoneoColors.t70),
                        ),
                        Text(won(cats[i].total), style: MoneoText.b14b),
                        Icon(
                          selected == i
                              ? Icons.expand_more
                              : Icons.chevron_right,
                          size: 16,
                          color: MoneoColors.t70,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          Text(
            '카테고리를 누르면 상세 내역을 볼 수 있어요.',
            style: MoneoText.c12.copyWith(color: MoneoColors.t70),
          ),
        ],
      ),
    );
  }
}

/// 월별 소비 추이 — 6개월 막대 + 평균 점선 + 지난달 대비 문장
class _TrendCard extends StatelessWidget {
  const _TrendCard({
    required this.month,
    required this.trend,
    required this.ai,
  });

  final DateTime month;
  final List<MonthlyTrend> trend;
  final AiAnalysis? ai;

  @override
  Widget build(BuildContext context) {
    int monthsWithExpenses = 0;
    int expenseSum = 0;
    for (final monthTotal in trend) {
      if (monthTotal.totalExpense > 0) {
        monthsWithExpenses++;
        expenseSum += monthTotal.totalExpense;
      }
    }
    int? average;
    if (monthsWithExpenses > 0) {
      average = expenseSum ~/ monthsWithExpenses;
    }
    final now = DateTime.now();
    final inProgress = now.year == month.year && now.month == month.month;
    String? caption;
    if (inProgress && ai?.expenseChangeRate != null) {
      final changePercent = ai!.expenseChangeRate!;
      caption =
          '${month.month}월 지출은 지난달 같은 기간보다 ${changePercent.abs().toStringAsFixed(1)}% '
          '${changePercent >= 0 ? '늘었어요' : '줄었어요'}.';
    } else if (trend.length >= 2 && trend[trend.length - 2].totalExpense > 0) {
      final currentExpense = trend.last.totalExpense;
      final previousExpense = trend[trend.length - 2].totalExpense;
      final changePercent =
          (currentExpense - previousExpense) / previousExpense * 100;
      caption =
          '${month.month}월 지출은 지난달보다 ${changePercent.abs().toStringAsFixed(1)}% '
          '${changePercent >= 0 ? '늘었어요' : '줄었어요'}.';
    }
    return MoneoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            children: [
              const Expanded(child: Text('월별 소비 추이', style: MoneoText.b16b)),
              if (average != null) ...[
                const DashLegend(),
                const SizedBox(width: 4),
                Text(
                  '$monthsWithExpenses개월 평균 ${manwon(average)}',
                  style: MoneoText.c12.copyWith(color: MoneoColors.t70),
                ),
              ],
            ],
          ),
          TrendBarChart(
            key: const Key('trendChart'),
            average: average,
            bars: [
              for (final monthTotal in trend)
                TrendBar(
                  label: '${monthTotal.month.month}월',
                  value: monthTotal.totalExpense,
                  highlight:
                      monthTotal.month.year == month.year &&
                      monthTotal.month.month == month.month,
                ),
            ],
          ),
          if (caption != null)
            Text(
              caption,
              style: MoneoText.c12.copyWith(color: MoneoColors.t70),
            ),
        ],
      ),
    );
  }
}
