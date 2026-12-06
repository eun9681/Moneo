import 'package:flutter/material.dart';

import '../api/storage.dart';
import '../api/local_api.dart';
import '../models/models.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/extras.dart';
import '../widgets/widgets.dart';
import 'transaction.dart';

class LedgerScreen extends StatefulWidget {
  const LedgerScreen({
    super.key,
    required this.api,
    required this.user,
    this.initialMonth,
    this.refreshToken = 0,
  });

  final LocalMoneoApi api;
  final AppUser user;
  final DateTime? initialMonth;

  // 하단 메뉴로 다시 들어올 때마다 바뀌는 값 
  final int refreshToken;

  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

enum _TypeFilter { all, income, expense }

class _LedgerScreenState extends State<LedgerScreen> {
  late DateTime _month;
  List<Transaction> _items = [];
  MonthlySummary? _summary;
  bool _loading = true;
  String? _error;

  _TypeFilter _typeFilter = _TypeFilter.all;
  ({String id, String name})? _categoryFilter;
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    final now = widget.initialMonth ?? DateTime.now();
    _month = DateTime(now.year, now.month);
    _load();
  }

  @override
  void didUpdateWidget(LedgerScreen old) {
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
        widget.api.getEntries(widget.user.id, _month),
        widget.api.summary(widget.user.id, _month),
      ]);
      if (!mounted) return;
      setState(() {
        _items = results[0] as List<Transaction>;
        _summary = results[1] as MonthlySummary;
        bool selectedEntryExists = false;
        for (final entry in _items) {
          if (entry.id == _selectedId) {
            selectedEntryExists = true;
            break;
          }
        }
        if (!selectedEntryExists) {
          _selectedId = null;
        }
      });
    } on LocalDataException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _moveMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _selectedId = null;
    });
    _load();
  }

  List<Transaction> get _filtered {
    final categoryId = _categoryFilter?.id;
    final type = switch (_typeFilter) {
      _TypeFilter.all => null,
      _TypeFilter.income => TxType.income,
      _TypeFilter.expense => TxType.expense,
    };

    final matches = <Transaction>[];
    for (final item in _items) {
      if (type != null && item.type != type) continue;
      if (categoryId != null && item.categoryId != categoryId) continue;
      matches.add(item);
    }
    return matches;
  }

  bool get _filtering =>
      _typeFilter != _TypeFilter.all || _categoryFilter != null;

  void _clearFilter() => setState(() {
    _typeFilter = _TypeFilter.all;
    _categoryFilter = null;
  });

  // 카테고리
  Future<void> _pickTag() async {
    final entriesByCategory = <String, Transaction>{};
    for (final entry in _items) {
      if (!entriesByCategory.containsKey(entry.categoryId)) {
        entriesByCategory[entry.categoryId] = entry;
      }
    }
    final picked = await showModalBottomSheet<({String id, String name})?>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text('카테고리 선택', style: MoneoText.t20),
              ),
              ListTile(
                leading: const Icon(Icons.clear_all),
                title: const Text('전체 카테고리'),
                onTap: () => Navigator.pop(ctx, (id: '', name: '')),
              ),
              for (final entry in entriesByCategory.values)
                ListTile(
                  leading: CategoryCircle(
                    icon: entry.categoryIcon,
                    color: entry.categoryColor,
                    size: 32,
                    iconSize: 16,
                  ),
                  title: Text(entry.categoryName),
                  trailing: _categoryFilter?.id == entry.categoryId
                      ? const Icon(Icons.check, color: MoneoColors.primary)
                      : null,
                  onTap: () => Navigator.pop(ctx, (
                    id: entry.categoryId,
                    name: entry.categoryName,
                  )),
                ),
            ],
          ),
        );
      },
    );
    // 바깥 닫으면(null), 카테고리 필터 해제
    if (!mounted || picked == null) return;
    setState(() {
      if (picked.id.isEmpty) {
        _categoryFilter = null;
      } else {
        _categoryFilter = picked;
      }
    });
  }

  Future<void> _openForm({Transaction? editing}) async {
    final today = dateOnly(DateTime.now());
    DateTime initialDate = DateTime(_month.year, _month.month);
    if (today.year == _month.year && today.month == _month.month) {
      initialDate = today;
    }
    final saved = await Navigator.of(context).push<Transaction>(
      MaterialPageRoute(
        builder: (_) {
          return TransactionFormScreen(
            api: widget.api,
            user: widget.user,
            initialDate: initialDate,
            editing: editing,
          );
        },
      ),
    );
    if (saved == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(editing == null ? '내역을 등록했어요.' : '내역을 수정했어요.')),
    );
    _month = DateTime(saved.date.year, saved.date.month);
    _selectedId = saved.id;
    await _load();
  }

  // 삭제 확인
  Future<void> _delete(Transaction tx) async {
    final ok = await askConfirm(
      context,
      icon: Icons.delete_outline,
      title: '이 내역을 삭제할까요?',
      message: '삭제한 내역은 되돌릴 수 없습니다.',
      cancelLabel: '취소',
      confirmLabel: '삭제',
    );
    if (!ok || !mounted) return;
    try {
      await widget.api.removeEntry(widget.user.id, tx.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('내역을 삭제했어요.')));
      _selectedId = null;
      await _load();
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
      appBar: const MoneoAppBar(title: '가계부'),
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
            _SummaryCard(summary: _summary),
            const SizedBox(height: 16),
            _filters(),
            const SizedBox(height: 16),
            ..._body(),
          ],
        ),
      ),
    );
  }

  Widget _filters() {
    return MoneoChips(
      children: [
        MoneoChip(label: '전체', selected: !_filtering, onTap: _clearFilter),
        MoneoChip(
          label: '수입',
          selected: _typeFilter == _TypeFilter.income,
          onTap: () {
            setState(() {
              _typeFilter = _TypeFilter.income;
            });
          },
        ),
        MoneoChip(
          label: '지출',
          selected: _typeFilter == _TypeFilter.expense,
          onTap: () {
            setState(() {
              _typeFilter = _TypeFilter.expense;
            });
          },
        ),
        MoneoChip(
          label: _categoryFilter?.name ?? '카테고리',
          dropdown: true,
          selected: _categoryFilter != null,
          onTap: _pickTag,
        ),
      ],
    );
  }

  List<Widget> _body() {
    final addButton = MoneoButton(
      key: const Key('addButton'),
      label: '+ 내역 등록하기',
      onPressed: () => _openForm(),
    );

    if (_loading && _items.isEmpty && _error == null) {
      return const [
        MoneoStateCard(
          icon: Icons.hourglass_empty,
          iconColor: MoneoColors.sky,
          title: '불러오는 중입니다.',
          message: '잠시만 기다려 주세요.',
          loading: true,
        ),
      ];
    }
    if (_error != null) {
      // 데이터 조회 실패
      return [
        MoneoStateCard(
          icon: Icons.error_outline,
          iconColor: MoneoColors.primary,
          title: '데이터를 불러오지 못했습니다.',
          message: '네트워크 상태를 확인한 뒤 다시 시도해 주세요.\n($_error)',
          buttonLabel: '다시 불러오기',
          buttonType: MoneoButtonType.secondary,
          onPressed: _load,
        ),
      ];
    }
    if (_items.isEmpty) {
      return [
        MoneoStateCard(
          icon: Icons.inbox_outlined,
          iconColor: MoneoColors.navy,
          title: '등록된 내역이 없습니다.',
          message: '첫 수입·지출 내역을 등록해 보세요.',
          buttonLabel: '첫 내역 등록하기',
          onPressed: () => _openForm(),
        ),
      ];
    }
    final list = _filtered;
    if (list.isEmpty) {
      return [
        MoneoStateCard(
          icon: Icons.search,
          iconColor: MoneoColors.sky,
          title: '조건에 맞는 내역이 없습니다.',
          message: '필터를 변경하거나 초기화해 보세요.',
          buttonLabel: '필터 초기화',
          buttonType: MoneoButtonType.secondary,
          onPressed: _clearFilter,
        ),
        const SizedBox(height: 16),
        addButton,
      ];
    }

    final transactionsByDate = <DateTime, List<Transaction>>{};
    for (final transaction in list) {
      final date = dateOnly(transaction.date);
      final dayItems = transactionsByDate.putIfAbsent(date, () => []);
      dayItems.add(transaction);
    }
    return [
      for (final entry in transactionsByDate.entries) ...[
        _DayGroup(
          date: entry.key,
          items: entry.value,
          selectedId: _selectedId,
          onTap: (transaction) {
            setState(() {
              if (_selectedId == transaction.id) {
                _selectedId = null;
              } else {
                _selectedId = transaction.id;
              }
            });
          },
          onEdit: (transaction) => _openForm(editing: transaction),
          onDelete: _delete,
        ),
        const SizedBox(height: 16),
      ],
      addButton,
    ];
  }
}

// 총수입, 총지출, 차액 카드
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});

  final MonthlySummary? summary;

  @override
  Widget build(BuildContext context) {
    final income = summary?.totalIncome ?? 0;
    final expense = summary?.totalExpense ?? 0;
    final diff = income - expense;
    Widget cell(String label, String value) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: MoneoText.c12.copyWith(color: MoneoColors.white75),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: MoneoText.b14b.copyWith(color: Colors.white),
              ),
            ),
          ],
        ),
      );
    }

    return MoneoCard(
      style: MoneoCardStyle.wine,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          cell('총수입', won(income)),
          const SizedBox(width: 8),
          cell('총지출', won(expense)),
          const SizedBox(width: 8),
          cell('차액', '${diff >= 0 ? '+' : '-'}${won(diff.abs())}'),
        ],
      ),
    );
  }
}

/// 날짜별 내역 그룹
class _DayGroup extends StatelessWidget {
  const _DayGroup({
    required this.date,
    required this.items,
    required this.selectedId,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final DateTime date;
  final List<Transaction> items;
  final String? selectedId;
  final ValueChanged<Transaction> onTap;
  final ValueChanged<Transaction> onEdit;
  final ValueChanged<Transaction> onDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(dayLabel(date), style: MoneoText.b14b),
          ],
        ),
        for (final tx in items) ...[
          const SizedBox(height: 8),
          TransactionTile(
            tx: tx,
            selected: tx.id == selectedId,
            onTap: () => onTap(tx),
          ),
          if (tx.id == selectedId) ...[
            const SizedBox(height: 8),
            MoneoButtons(
              children: [
                MoneoButton(
                  key: const Key('editButton'),
                  label: '수정',
                  type: MoneoButtonType.secondary,
                  onPressed: () => onEdit(tx),
                ),
                MoneoButton(
                  key: const Key('deleteButton'),
                  label: '삭제',
                  type: MoneoButtonType.secondary,
                  onPressed: () => onDelete(tx),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}
