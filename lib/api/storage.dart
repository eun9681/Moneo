import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class LocalDataException implements Exception {
  const LocalDataException({required this.message});

  final String message;

  @override
  String toString() => message;
}

// 저장 키의 중간 부분에 쓰이는 이름
enum RecordCollection { transactions, budgets, fixed }

// 기기 저장소에서 기록을 읽고 저장
class LocalStorage {
  LocalStorage(SharedPreferencesAsync? preferences)
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  static const _appPrefix = 'moneo.v1';
  static const _profileKey = '$_appPrefix.profile';

  String _prefix(RecordCollection collection) {
    return '$_appPrefix.${collection.name}.';
  }

  // 저장소 오류
  Future<T> _tryStore<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (_) {
      throw const LocalDataException(
        message: '기기 저장소에 접근할 수 없습니다. 저장소 사용이 허용되어 있는지 확인해 주세요.',
      );
    }
  }

  Future<DateTime> profileDate() {
    return _tryStore(() async {
      final savedDate = await _preferences.getString(_profileKey);
      if (savedDate != null) {
        return DateTime.parse(savedDate);
      }

      final createdAt = DateTime.now();
      await _preferences.setString(_profileKey, createdAt.toIso8601String());
      return createdAt;
    });
  }

  Future<List<Map<String, dynamic>>> readRows(
    RecordCollection collection, {
    String? ownerId,
  }) {
    return _tryStore(() async {
      final prefix = _prefix(collection);
      final savedValues = await _preferences.getAll();
      final records = <Map<String, dynamic>>[];
      for (final entry in savedValues.entries) {
        if (!entry.key.startsWith(prefix)) {
          continue;
        }

        final savedJson = entry.value as String;
        final record = jsonDecode(savedJson) as Map<String, dynamic>;
        if (ownerId != null && record['ownerId'] != ownerId) {
          continue;
        }

        records.add(record);
      }
      return records;
    });
  }

  Future<void> saveRow(
    RecordCollection collection,
    String id,
    Map<String, dynamic> record,
  ) {
    final key = '${_prefix(collection)}$id';
    return _tryStore(() async {
      final savedJson = jsonEncode(record);
      await _preferences.setString(key, savedJson);
    });
  }

  Future<void> removeRow(RecordCollection collection, String id) {
    final key = '${_prefix(collection)}$id';
    return _tryStore(() => _preferences.remove(key));
  }
}
