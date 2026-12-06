library;

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme.dart';
import '../util/format.dart';
import 'widgets.dart';

// 월 이동
class MonthBar extends StatelessWidget {
  const MonthBar({
    super.key,
    required this.month,
    required this.onPrev,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        MoneoIconButton(
          icon: Icons.chevron_left,
          tooltip: '이전 달',
          onPressed: onPrev,
        ),
        Expanded(
          child: Text(
            monthLabel(month),
            textAlign: TextAlign.center,
            style: MoneoText.b16b,
          ),
        ),
        MoneoIconButton(
          icon: Icons.chevron_right,
          tooltip: '다음 달',
          onPressed: onNext,
        ),
      ],
    );
  }
}

// 메모, 결제수단 + 금액
// 수입은 +, 지출은 - ,카드 안 목록
class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.tx,
    this.selected = false,
    this.onTap,
    this.tinted = false,
  });

  final Transaction tx;
  final bool selected;
  final VoidCallback? onTap;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final income = tx.type == TxType.income;
    final sub = [
      if (tx.description != null && tx.description!.isNotEmpty) tx.description!,
      if (tx.paymentMethod != null) tx.paymentMethod!.label,
    ].join(' · ');
    return Semantics(
      selected: selected,
      button: onTap != null,
      child: Material(
        color: tinted ? MoneoColors.background : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MoneoRadius.card),
          side: selected
              ? const BorderSide(color: MoneoColors.primary, width: 2)
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(MoneoRadius.card),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CategoryCircle(icon: tx.categoryIcon, color: tx.categoryColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        income ? '${tx.categoryName} (수입)' : tx.categoryName,
                        style: MoneoText.b14b,
                      ),
                      if (sub.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MoneoText.c12.copyWith(color: MoneoColors.t70),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${income ? '+' : '-'}${won(tx.amount)}',
                  style: MoneoText.b16b.copyWith(
                    color: income ? MoneoColors.income : MoneoColors.wine,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// .bar — 높이 8 진행 막대
class MoneoProgressBar extends StatelessWidget {
  const MoneoProgressBar({
    super.key,
    required this.value,
    this.color = MoneoColors.primary,
    this.onDark = false,
  });

  // 0~1 (넘으면 꽉 참)
  final double value;
  final Color color;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    double fillRatio = 0.0;
    if (!value.isNaN) {
      fillRatio = value.clamp(0.0, 1.0);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 8,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(
              color: onDark ? const Color(0x2EFFFFFF) : MoneoColors.background,
            ),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: fillRatio,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 분석 보기
class MoneoLink extends StatelessWidget {
  const MoneoLink({
    super.key,
    required this.label,
    required this.onTap,
    this.color = const Color(0xCC152434),
  });

  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 48,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: MoneoText.b14b.copyWith(color: color)),
            const SizedBox(width: 2),
            Icon(Icons.chevron_right, size: 16, color: color),
          ],
        ),
      ),
    );
  }
}

class MoneoPill extends StatelessWidget {
  const MoneoPill(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0x407DB6DA),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text, style: MoneoText.c12b.copyWith(color: Colors.white)),
    );
  }
}

// 원형 기능 아이콘
class IconCircle extends StatelessWidget {
  const IconCircle({
    super.key,
    required this.icon,
    required this.background,
    required this.color,
    this.size = 32,
    this.iconSize = 18,
  });

  final IconData icon;
  final Color background;
  final Color color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(icon, size: iconSize, color: color),
    );
  }
}

// 카드 제목 줄
class CardHeader extends StatelessWidget {
  const CardHeader({
    super.key,
    required this.title,
    this.leading,
    this.trailing,
  });

  final String title;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 8)],
        Expanded(child: Text(title, style: MoneoText.b16b)),
        ?trailing,
      ],
    );
  }
}

// 구분선
class MoneoDivider extends StatelessWidget {
  const MoneoDivider({super.key});

  @override
  Widget build(BuildContext context) =>
      Container(height: 1, color: MoneoColors.t10);
}

// 범례 점
class ColorDot extends StatelessWidget {
  const ColorDot({super.key, required this.color, this.size = 12});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

// 로딩·오류 상태
class LoadState extends StatelessWidget {
  const LoadState({super.key, this.error, required this.onRetry});

  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (error == null) {
      return const MoneoStateCard(
        icon: Icons.hourglass_empty,
        iconColor: MoneoColors.sky,
        title: '불러오는 중입니다.',
        message: '잠시만 기다려 주세요.',
        loading: true,
      );
    }
    return MoneoStateCard(
      icon: Icons.error_outline,
      iconColor: MoneoColors.primary,
      title: '데이터를 불러오지 못했습니다.',
      message: '네트워크 상태를 확인한 뒤 다시 시도해 주세요.\n($error)',
      buttonLabel: '다시 불러오기',
      buttonType: MoneoButtonType.secondary,
      onPressed: onRetry,
    );
  }
}

// 바텀시트
Future<T?> openSheet<T>(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext sheetContext) builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: MoneoText.t20.copyWith(color: MoneoColors.wine),
                      ),
                    ),
                    MoneoIconButton(
                      icon: Icons.close,
                      tooltip: '닫기',
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                builder(ctx),
              ],
            ),
          ),
        ),
      );
    },
  );
}
