import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/storage.dart';
import '../api/local_api.dart';
import '../models/models.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/thousands.dart';
import '../widgets/widgets.dart';

//등록·수정 공용 폼
class TransactionFormScreen extends StatefulWidget {
  const TransactionFormScreen({
    super.key,
    required this.api,
    required this.user,
    required this.initialDate,
    this.editing,
  });

  final LocalMoneoApi api;
  final AppUser user;
  final DateTime initialDate;
  final Transaction? editing;

  @override
  State<TransactionFormScreen> createState() => _TransactionFormScreenState();
}

class _TransactionFormScreenState extends State<TransactionFormScreen> {
  final _amount = TextEditingController();
  final _memo = TextEditingController();
  final _amountFocus = FocusNode();

  TxType _type = TxType.expense;
  List<Category> _categories = [];
  String? _categoryId;
  late DateTime _date;
  PaymentMethod? _paymentMethod = PaymentMethod.card;

  bool _loadingCategories = true;
  String? _categoryLoadError;
  bool _saving = false;
  String? _saveError;
  String? _amountError;
  String? _categoryError;

  late final String _initialSnapshot;

  bool get _editMode => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final entry = widget.editing;
    if (entry != null) {
      // 수정 모드
      _type = entry.type;
      _amount.text = comma(entry.amount);
      _categoryId = entry.categoryId;
      _date = entry.date;
      _paymentMethod = entry.paymentMethod;
      _memo.text = entry.description ?? '';
    } else {
      _date = widget.initialDate;
    }
    _initialSnapshot = _snapshot();
    _amountFocus.addListener(() => setState(() {}));
    _loadTags();
  }

  @override
  void dispose() {
    _amount.dispose();
    _memo.dispose();
    _amountFocus.dispose();
    super.dispose();
  }

  String _snapshot() {
    final formValues = [
      _type,
      _amount.text,
      _categoryId,
      dateText(_date),
      _paymentMethod,
      _memo.text,
    ];
    return formValues.join('|');
  }

  bool get _dirty => _snapshot() != _initialSnapshot;

  Future<void> _loadTags() async {
    setState(() {
      _loadingCategories = true;
      _categoryLoadError = null;
    });
    try {
      final list = await widget.api.categories();
      if (mounted) setState(() => _categories = list);
    } on LocalDataException catch (e) {
      if (mounted) setState(() => _categoryLoadError = e.message);
    } finally {
      if (mounted) setState(() => _loadingCategories = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: '날짜 선택',
    );
    if (picked != null) setState(() => _date = picked);
  }

  // 입력 검증, 저장
  Future<void> _save() async {
    if (_saving) return;
    final amount = int.tryParse(_amount.text.replaceAll(',', ''));
    setState(() {
      _amountError = null;
      if (amount == null || amount <= 0) {
        _amountError = '올바른 금액을 입력해 주세요.';
      }
      _categoryError = null;
      if (_categoryId == null) {
        _categoryError = '카테고리를 선택해 주세요.';
      }
      _saveError = null;
    });
    if (_amountError != null || _categoryError != null) return;

    final input = NewTransaction(
      ownerId: widget.user.id,
      type: _type,
      amount: amount!,
      categoryId: _categoryId!,
      date: _date,
      description: _memo.text,
      paymentMethod: _paymentMethod,
    );
    setState(() => _saving = true);
    try {
      final entry = widget.editing;
      final Transaction saved;
      if (entry != null) {
        saved = await widget.api.editEntry(entry.id, input);
      } else {
        saved = await widget.api.addEntry(input);
      }
      if (mounted) Navigator.of(context).pop(saved);
    } on LocalDataException catch (e) {
      if (mounted) setState(() => _saveError = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // 취소
  Future<void> _cancel() async {
    if (!_dirty) {
      Navigator.of(context).pop();
      return;
    }
    final leave = await askConfirm(
      context,
      icon: Icons.error_outline,
      title: '작성 중인 내용을 버릴까요?',
      message: '저장하지 않은 변경 사항은 사라집니다.',
      cancelLabel: '계속 작성',
      confirmLabel: '나가기',
    );
    if (leave && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final noun = _type == TxType.expense ? '지출' : '수입';
    String saveLabel = '등록하기';
    if (_saveError != null) {
      saveLabel = '다시 시도';
    } else if (_editMode) {
      saveLabel = '수정 완료';
    }
    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Scaffold(
        appBar: MoneoAppBar(
          title: '$noun ${_editMode ? '수정' : '등록'}',
          onBack: _cancel,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            // 구분
            const Text('구분', style: MoneoText.b14b),
            const SizedBox(height: 8),
            MoneoChips(
              fill: true,
              children: [
                for (final type in [TxType.income, TxType.expense])
                  MoneoChip(
                    label: type.label,
                    selected: _type == type,
                    onTap: () {
                      setState(() {
                        if (_type != type) {
                          _categoryId = null;
                        }
                        _type = type;
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 24),
            _AmountCard(
              controller: _amount,
              focusNode: _amountFocus,
              onChanged: (_) {
                setState(() {
                  _amountError = null;
                });
              },
            ),
            if (_amountError != null) ...[
              const SizedBox(height: 8),
              MoneoErrorText(_amountError!),
            ],
            const SizedBox(height: 24),
            // 카테고리
            const Text('카테고리', style: MoneoText.b14b),
            const SizedBox(height: 8),
            _tagPicker(),
            if (_categoryError != null) ...[
              const SizedBox(height: 8),
              MoneoErrorText(_categoryError!),
            ],
            const SizedBox(height: 24),
            MoneoSelectBox(
              boxKey: const Key('dateBox'),
              label: '날짜',
              value: dotDate(_date),
              icon: Icons.calendar_today_outlined,
              onTap: _pickDate,
            ),
            const SizedBox(height: 24),
            // 결제 수단
            const Text('결제 수단 (선택)', style: MoneoText.b14b),
            const SizedBox(height: 8),
            MoneoChips(
              children: [
                for (final method in [
                  PaymentMethod.cash,
                  PaymentMethod.card,
                  PaymentMethod.transfer,
                  PaymentMethod.etc,
                ])
                  MoneoChip(
                    label: method.label,
                    selected: _paymentMethod == method,
                    onTap: () {
                      setState(() {
                        if (_paymentMethod == method) {
                          _paymentMethod = null;
                        } else {
                          _paymentMethod = method;
                        }
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 24),
            MoneoField(
              label: '메모 (선택)',
              fieldKey: const Key('memoField'),
              controller: _memo,
              hint: '예: 점심 식사',
              maxLength: 255,
              onChanged: (_) => setState(() {}),
            ),
            if (_saveError != null) ...[
              const SizedBox(height: 16),
              _SaveErrorCard(message: _saveError!),
            ],
            const SizedBox(height: 24),
            MoneoButtons(
              children: [
                MoneoButton(
                  label: '취소',
                  type: MoneoButtonType.secondary,
                  onPressed: _cancel,
                ),
                MoneoButton(
                  key: const Key('saveButton'),
                  label: saveLabel,
                  loading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tagPicker() {
    if (_loadingCategories) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Center(
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: MoneoColors.primary,
          ),
        ),
      );
    }
    if (_categoryLoadError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MoneoErrorText('카테고리를 불러오지 못했습니다. $_categoryLoadError'),
          const SizedBox(height: 8),
          MoneoButton(
            label: '다시 불러오기',
            type: MoneoButtonType.secondary,
            onPressed: _loadTags,
          ),
        ],
      );
    }
    final categoryButtons = <Widget>[];
    for (final category in _categories) {
      if (category.type == _type) {
        final button = MoneoChip(
          label: category.name,
          icon: tagIcon(category.icon),
          iconColor: tagColors(category.color).foreground,
          selected: _categoryId == category.id,
          onTap: () => setState(() {
            _categoryId = category.id;
            _categoryError = null;
          }),
        );
        categoryButtons.add(button);
      }
    }
    return MoneoChips(children: categoryButtons);
  }
}

// 금액 입력
class _AmountCard extends StatelessWidget {
  const _AmountCard({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final focused = focusNode.hasFocus;
    return MoneoCard(
      style: MoneoCardStyle.dark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('금액', style: MoneoText.c12.copyWith(color: MoneoColors.white75)),
          const SizedBox(height: 4),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: focusNode.requestFocus,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: IntrinsicWidth(
                    child: TextField(
                      key: const Key('amountField'),
                      controller: controller,
                      focusNode: focusNode,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(12),
                        ThousandsFormatter(),
                      ],
                      onChanged: onChanged,
                      cursorColor:  Colors.white,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        hintText: controller.text.isEmpty ? '금액을 입력하세요' : null,
                        hintStyle: const TextStyle(
                          fontSize: 20,
                          color: Color(0x80FFFFFF),
                        ),
                      ),
                    ),
                  ),
                ),
                if (controller.text.isNotEmpty)
                  const Text(
                    '원',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                const Spacer(),
                if (focused)
                  Text(
                    '입력 중',
                    style: MoneoText.c12b.copyWith(color: Colors.white),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Container(
            height: 2,
            color: focused ? Colors.white : const Color(0x33FFFFFF),
          ),
        ],
      ),
    );
  }
}

// 저장 실패
class _SaveErrorCard extends StatelessWidget {
  const _SaveErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MoneoCard(
      outline: MoneoColors.primary,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: MoneoColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('저장에 실패했습니다.', style: MoneoText.b14b),
                const SizedBox(height: 2),
                Text(
                  '입력한 내용은 그대로 유지돼요. 잠시 후 다시 시도해 주세요.\n$message',
                  style: MoneoText.c13.copyWith(color: MoneoColors.t70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}