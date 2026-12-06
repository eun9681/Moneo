library;

const weekdays = ['월', '화', '수', '목', '금', '토', '일'];

String comma(int value) {
  final s = value.abs().toString();
  final buffer = StringBuffer();
  for (int i = 0; i <s.length;i++){
    if (i != 0 && (s.length - i) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(s[i]);
  }
  return (value < 0 ? '-' : '') + buffer.toString();
}

String won(int value) {
  return '${comma(value)}원';
}

String dateText(DateTime d) =>
  '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String monthText(DateTime d) =>
  '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

String monthLabel(DateTime d) => 
  '${d.year}년 ${d.month}월';

String dayLabel(DateTime d) =>
  '${d.month}월 ${d.day}일 (${weekdays[d.weekday - 1]})';

DateTime dateOnly(DateTime d) =>
  DateTime(d.year, d.month, d.day);

// 숫자를 만원 단위로 변환
String manwon(int value) {
  if (value.abs() < 10000) {
    return comma(value);
  }

  double v = (value / 1000).round() / 10;

  String text;
  if (v == v.toInt()) {
    text = v.toStringAsFixed(0);
  } else {
    text = v.toStringAsFixed(1);
  }

  return '$text만';
}

int? parseAmount(String text) {
  String cleaned = text.replaceAll(',', '').trim();
  return int.tryParse(cleaned);
}

String shortDate(DateTime date) => '${date.month}.${date.day}';

String dotDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  final weekday = weekdays[date.weekday - 1];
  return '${date.year}.$month.$day ($weekday)';
}