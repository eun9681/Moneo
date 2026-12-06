library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// .appbar — 높이 56, 제목 20 bold 와인색. back이 있으면 왼쪽 48 터치 영역의 ‹ 버튼
class MoneoAppBar extends StatelessWidget implements PreferredSizeWidget {
  const MoneoAppBar({super.key, this.title, this.titleWidget, this.onBack});

  final String? title;
  final Widget? titleWidget;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: 56,
        child: Padding(
          padding: EdgeInsets.only(left: onBack != null ? 0 : 16, right: 8),
          child: Row(
            children: [
              if (onBack != null)
                MoneoIconButton(
                  icon: Icons.chevron_left,
                  tooltip: '뒤로',
                  onPressed: onBack!,
                  size: 28,
                ),
              Expanded(
                child: titleWidget != null
                    // 시안: 로고 등 제목 위젯도 왼쪽 정렬
                    ? Align(alignment: Alignment.centerLeft, child: titleWidget)
                    : Text(title ?? '', style: MoneoText.appBar),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// .ib — 48×48 터치 영역 아이콘 버튼
class MoneoIconButton extends StatelessWidget {
  const MoneoIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 24,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onPressed,
        radius: 24,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, size: size, color: color ?? MoneoColors.navy),
        ),
      ),
    );
  }
}

enum MoneoButtonType { primary, secondary }

/// .btn — 높이 48, 모서리 12. primary(버건디)·secondary(흰색 + 테두리). loading이면 "저장 중..."
class MoneoButton extends StatelessWidget {
  const MoneoButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.type = MoneoButtonType.primary,
    this.loading = false,
    this.loadingLabel = '저장 중...',
  });

  final String label;
  final VoidCallback? onPressed;
  final MoneoButtonType type;
  final bool loading;
  final String loadingLabel;

  @override
  Widget build(BuildContext context) {
    final primary = type == MoneoButtonType.primary;
    final fg = primary ? Colors.white : MoneoColors.navy;
    return Material(
      color: primary ? MoneoColors.primary : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MoneoRadius.button),
        side: primary
            ? BorderSide.none
            : const BorderSide(color: MoneoColors.t30),
      ),
      child: InkWell(
        onTap: loading ? null : onPressed,
        borderRadius: BorderRadius.circular(MoneoRadius.button),
        child: SizedBox(
          height: 48,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (loading) ...[
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: fg,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  loading ? loadingLabel : label,
                  style: MoneoText.b16b.copyWith(color: fg),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// .btns — 버튼을 같은 너비로 나란히
class MoneoButtons extends StatelessWidget {
  const MoneoButtons({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (int i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: children[i]),
        ],
      ],
    );
  }
}

/// .err-msg — 경고 아이콘 + 버건디 13px 문장 (색만으로 오류를 표시하지 않음)
class MoneoErrorText extends StatelessWidget {
  const MoneoErrorText(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(
            Icons.error_outline,
            size: 16,
            color: MoneoColors.primary,
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            message,
            style: MoneoText.c13.copyWith(color: MoneoColors.primary),
          ),
        ),
      ],
    );
  }
}

/// .fld — 라벨 + 높이 48 입력 상자(모서리 10). 포커스·오류 시 버건디 2px 테두리, 오류 시 아이콘과 문장
class MoneoField extends StatelessWidget {
  const MoneoField({
    super.key,
    required this.label,
    required this.controller,
    this.fieldKey,
    this.hint,
    this.error,
    this.keyboardType,
    this.inputFormatters,
    this.onChanged,
    this.maxLength,
  });

  final String label;
  final TextEditingController controller;
  final Key? fieldKey;
  final String? hint;
  final String? error;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    final hasError = error != null;
    OutlineInputBorder border(Color color, double width) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(MoneoRadius.input),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    OutlineInputBorder enabledBorder = border(MoneoColors.t25, 1);
    Widget? errorIcon;
    if (hasError) {
      enabledBorder = border(MoneoColors.primary, 2);
      errorIcon = const Icon(
        Icons.error_outline,
        size: 20,
        color: MoneoColors.primary,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: MoneoText.b14b),
        const SizedBox(height: 8),
        TextField(
          key: fieldKey,
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: [
            ...?inputFormatters,
            if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
          ],
          onChanged: onChanged,
          style: MoneoText.b16.copyWith(color: MoneoColors.navy),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: Colors.white,
            hintText: hint,
            hintStyle: MoneoText.b16.copyWith(color: MoneoColors.t50),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 13,
            ), // 높이 48 (시안 .fld .box)
            enabledBorder: enabledBorder,
            focusedBorder: border(MoneoColors.primary, 2),
            suffixIcon: errorIcon,
          ),
        ),
        if (hasError) ...[const SizedBox(height: 8), MoneoErrorText(error!)],
      ],
    );
  }
}

/// .fld 모양의 누르는 상자 (날짜 선택 등)
class MoneoSelectBox extends StatelessWidget {
  const MoneoSelectBox({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.icon,
    this.boxKey,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final IconData? icon;
  final Key? boxKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: MoneoText.b14b),
        const SizedBox(height: 8),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(MoneoRadius.input),
            side: const BorderSide(color: MoneoColors.t25),
          ),
          child: InkWell(
            key: boxKey,
            onTap: onTap,
            borderRadius: BorderRadius.circular(MoneoRadius.input),
            child: SizedBox(
              height: 48,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(child: Text(value, style: MoneoText.b16)),
                    if (icon != null)
                      Icon(icon, size: 20, color: MoneoColors.t70),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// .chip — 높이 40 알약 모양. 선택 시 버건디 배경 + 체크 아이콘(색만으로 선택 표시 안 함)
class MoneoChip extends StatelessWidget {
  const MoneoChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.iconColor,
    this.dropdown = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? iconColor;

  /// 시안의 "카테고리 ▾" — ▾ 문자는 Pretendard에 없어 아이콘으로 그림
  final bool dropdown;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? MoneoColors.primary : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? MoneoColors.primary : MoneoColors.t25,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (selected)
                    const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Icon(Icons.check, size: 16, color: Colors.white),
                    )
                  else if (icon != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(
                        icon,
                        size: 16,
                        color: iconColor ?? MoneoColors.navy,
                      ),
                    ),
                  Text(
                    label,
                    style: selected
                        ? MoneoText.b14b.copyWith(color: Colors.white)
                        : const TextStyle(
                            fontSize: 14,
                            color: MoneoColors.navy,
                          ),
                  ),
                  if (dropdown)
                    Icon(
                      Icons.arrow_drop_down,
                      size: 20,
                      color: selected ? Colors.white : MoneoColors.navy,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// .chips — 줄바꿈되는 칩 묶음. fill이면 같은 너비로 채움
class MoneoChips extends StatelessWidget {
  const MoneoChips({super.key, required this.children, this.fill = false});

  final List<Widget> children;
  final bool fill;

  @override
  Widget build(BuildContext context) {
    if (fill) return MoneoButtons(children: children);
    return Wrap(spacing: 8, runSpacing: 8, children: children);
  }
}

/// .card — 흰색(기본)·네이비(dark)·와인 그라데이션(wine), 모서리 16, 안쪽 여백 16
enum MoneoCardStyle { light, dark, wine }

class MoneoCard extends StatelessWidget {
  const MoneoCard({
    super.key,
    required this.child,
    this.style = MoneoCardStyle.light,
    this.padding = const EdgeInsets.all(16),
    this.outline,
  });

  final Widget child;
  final MoneoCardStyle style;
  final EdgeInsets padding;
  final Color? outline;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: switch (style) {
          MoneoCardStyle.light => Colors.white,
          MoneoCardStyle.dark => MoneoColors.navy,
          MoneoCardStyle.wine => MoneoColors.primary,
        },
        borderRadius: BorderRadius.circular(MoneoRadius.card),
        border: outline != null ? Border.all(color: outline!, width: 1) : null,
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(
          color: style == MoneoCardStyle.light
              ? MoneoColors.navy
              : Colors.white,
        ),
        child: child,
      ),
    );
  }
}

/// .circ — 원형 카테고리 아이콘
class CategoryCircle extends StatelessWidget {
  const CategoryCircle({
    super.key,
    required this.icon,
    required this.color,
    this.size = 40,
    this.iconSize = 20,
  });

  final String? icon;
  final String? color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = tagColors(color);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.background,
        shape: BoxShape.circle,
      ),
      child: Icon(tagIcon(icon), size: iconSize, color: colors.foreground),
    );
  }
}

/// .state — 빈 상태·오류·로딩 안내 카드 (아이콘 40 + 제목 + 설명 + 버튼)
class MoneoStateCard extends StatelessWidget {
  const MoneoStateCard({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.message,
    this.buttonLabel,
    this.onPressed,
    this.buttonType = MoneoButtonType.primary,
    this.loading = false,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String message;
  final String? buttonLabel;
  final VoidCallback? onPressed;
  final MoneoButtonType buttonType;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(MoneoRadius.card),
      ),
      child: Column(
        children: [
          if (loading)
            const SizedBox(
              width: 40,
              height: 40,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: MoneoColors.sky,
              ),
            )
          else
            Icon(icon, size: 40, color: iconColor),
          const SizedBox(height: 12),
          Text(title, style: MoneoText.b16b, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
            message,
            style: MoneoText.b14.copyWith(color: MoneoColors.t70),
            textAlign: TextAlign.center,
          ),
          if (buttonLabel != null) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: MoneoButton(
                label: buttonLabel!,
                onPressed: onPressed,
                type: buttonType,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// .dlg — 아이콘 + 제목, 설명, [보조, 주요] 버튼. 주요 버튼을 누르면 true
Future<bool> askConfirm(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String message,
  required String cancelLabel,
  required String confirmLabel,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0x99152434),
    builder: (ctx) {
      return Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(MoneoRadius.card),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 312),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 24, color: MoneoColors.primary),
                    const SizedBox(width: 8),
                    Expanded(child: Text(title, style: MoneoText.b16b)),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  style: MoneoText.b14.copyWith(color: MoneoColors.t70),
                ),
                const SizedBox(height: 16),
                MoneoButtons(
                  children: [
                    MoneoButton(
                      label: cancelLabel,
                      type: MoneoButtonType.secondary,
                      onPressed: () => Navigator.pop(ctx, false),
                    ),
                    MoneoButton(
                      label: confirmLabel,
                      onPressed: () => Navigator.pop(ctx, true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  return result == true;
}

/// 선택된 하단 메뉴의 아이콘과 글자는 버건디로 표시한다.
class MoneoBottomNav extends StatelessWidget {
  const MoneoBottomNav({
    super.key,
    required this.current,
    required this.onSelect,
  });

  final String current;
  final ValueChanged<String> onSelect;

  static const items = [
    ('홈', Icons.home_outlined),
    ('분석', Icons.pie_chart_outline),
    ('가계부', Icons.receipt_long_outlined),
    ('마이', Icons.person_outline),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: MoneoColors.t10)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (final (label, icon) in items)
                Expanded(
                  child: Semantics(
                    selected: label == current,
                    button: true,
                    child: InkWell(
                      onTap: () => onSelect(label),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            icon,
                            size: 24,
                            color: label == current
                                ? MoneoColors.primary
                                : MoneoColors.t70,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 12,
                              color: label == current
                                  ? MoneoColors.primary
                                  : MoneoColors.t70,
                              fontWeight: label == current
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 시안의 휴대폰 화면 폭(360)을 넓은 화면에서도 유지하기 위한 가운데 정렬 틀
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFF4F5F7),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ClipRect(child: child),
        ),
      ),
    );
  }
}
