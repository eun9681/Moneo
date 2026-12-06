import 'package:flutter/material.dart';

import '../api/local_api.dart';
import '../api/storage.dart';
import '../theme.dart';
import 'bottombar.dart';

// 가계부를 여는 스플래시 화면.
class StartScreen extends StatefulWidget {
  const StartScreen({super.key, required this.api});

  final LocalMoneoApi api;

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  bool _loading = false;
  String? _error;

  Future<void> _start() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = await widget.api.openProfile();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => MainShell(api: widget.api, user: user),
        ),
      );
    } on LocalDataException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOut,
                  onEnd: _start,
                  builder: (context, progress, logo) {
                    final logoScale = 0.9 + progress * 0.1;
                    return Opacity(
                      opacity: progress,
                      child: Transform.scale(scale: logoScale, child: logo),
                    );
                  },
                  child: Image.asset(
                    'assets/images/moneo_logo.webp',
                    key: const Key('moneoLogo'),
                    height: 180,
                    semanticLabel: 'MONEO',
                  ),
                ),
                if (_error case final error?) ...[
                  const SizedBox(height: 16),
                  Text(
                    error,
                    style: MoneoText.b14,
                    textAlign: TextAlign.center,
                  ),
                  TextButton(onPressed: _start, child: const Text('다시 시도')),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}