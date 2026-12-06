import 'package:flutter/material.dart';

import '../api/local_api.dart';
import '../models/models.dart';
import '../widgets/widgets.dart';
import 'analysis.dart';
import 'home.dart';
import 'ledger.dart';
import 'my.dart';

// 하단 메뉴
class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.api, required this.user});

  final LocalMoneoApi api;
  final AppUser user;

  static const tabs = ['홈', '분석', '가계부', '마이'];

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  String _tab = '홈';
  final _refreshNumbers = {for (final tab in MainShell.tabs) tab: 0};

  void _open(String tab) {
    setState(() {
      // 새로고침
      _refreshNumbers[tab] = _refreshNumbers[tab]! + 1;
      _tab = tab;
    });
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final user = widget.user;
    return Scaffold(
      bottomNavigationBar: MoneoBottomNav(current: _tab, onSelect: _open),
      body: IndexedStack(
        index: MainShell.tabs.indexOf(_tab),
        children: [
          HomeScreen(api: api, user: user, refreshToken: _refreshNumbers['홈']!),
          AnalysisScreen(
            api: api,
            user: user,
            refreshToken: _refreshNumbers['분석']!,
            onNavigate: _open,
          ),
          LedgerScreen(
            api: api,
            user: user,
            refreshToken: _refreshNumbers['가계부']!,
          ),
          MyScreen(api: api, user: user, refreshToken: _refreshNumbers['마이']!),
        ],
      ),
    );
  }
}
