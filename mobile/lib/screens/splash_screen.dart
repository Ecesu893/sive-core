import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../services/api_service.dart';
import 'bridge_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const _bg = Color(0xFF0B1220);
  static const _teal = Color(0xFF2EC4B6);

  late final AnimationController _bar;
  String _status = 'Sistem yükleniyor...';


 @override
 void initState() {
  super.initState();

  _bar = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  WidgetsBinding.instance.addPostFrameCallback((_) async {
  await Future.delayed(const Duration(milliseconds: 300));
  if (mounted) _boot();
});
}
  Future<void> _boot() async {
  final started = DateTime.now();

  final progress = _bar.animateTo(
    0.9,
    duration: const Duration(milliseconds: 2400),
    curve: Curves.easeOut,
  );

  final ok = await ApiService(AppSettings()).checkHealth();

  await progress;

  const minShow = Duration(seconds: 3);
  final elapsed = DateTime.now().difference(started);

  if (elapsed < minShow) {
    await Future.delayed(minShow - elapsed);
  }

  await _bar.animateTo(
    1.0,
    duration: const Duration(milliseconds: 250),
  );

  if (!mounted) return;

  setState(() {
    _status = ok
        ? 'Bağlantı hazır'
        : 'Bağlantı kurulamadı, devam ediliyor';
  });

  await Future.delayed(const Duration(milliseconds: 400));

  if (!mounted) return;

  Navigator.of(context).pushReplacement(
    PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 500),
      pageBuilder: (_, __, ___) => const BridgeScreen(),
      transitionsBuilder: (_, a, __, child) =>
          FadeTransition(opacity: a, child: child),
    ),
  );
}
  @override
  void dispose() {
    _bar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(40),
                  child: Image.asset('assets/icon.png', width: 180, height: 180),
                ),
                const SizedBox(height: 40),
                RichText(
                  text: TextSpan(
                    style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700),
                    children: [
                      TextSpan(text: 'Şive ', style: TextStyle(color: Colors.white)),
                      TextSpan(text: 'Köprüsü', style: TextStyle(color: _teal)),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'ŞİVE VE LEHÇE SES KÖPRÜSÜ',
                  style: TextStyle(
                    color: _teal,
                    fontSize: 14,
                    letterSpacing: 3,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Ses Analizi ve Köprü • v1.0.0',
                  style: TextStyle(color: Colors.white54, fontSize: 14),
                ),
              ],
            ),
          ),
          Positioned(
            left: 48,
            right: 48,
            bottom: 96,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _bar,
                  builder: (_, __) => ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: _bar.value,
                      minHeight: 6,
                      backgroundColor: Colors.white12,
                      valueColor: const AlwaysStoppedAnimation(_teal),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _status,
                  style: const TextStyle(color: Colors.white38, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}