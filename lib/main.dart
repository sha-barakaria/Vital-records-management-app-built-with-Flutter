import 'package:flutter/material.dart';

import 'db.dart';
import 'screens/lock_screen.dart';
import 'screens/main_shell.dart';
import 'screens/setup_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ArsipVitalApp());
}

class ArsipVitalApp extends StatelessWidget {
  const ArsipVitalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Arsip Vital',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const _AppGate(),
    );
  }
}

enum _AuthState { loading, needsSetup, locked, unlocked }

class _AppGate extends StatefulWidget {
  const _AppGate();

  @override
  State<_AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<_AppGate> {
  _AuthState _state = _AuthState.loading;

  @override
  void initState() {
    super.initState();
    _checkSetup();
  }

  Future<void> _checkSetup() async {
    final hasUser = await AppDatabase.instance.hasPengguna();
    if (!mounted) return;
    setState(() {
      _state = hasUser ? _AuthState.locked : _AuthState.needsSetup;
    });
  }

  void _unlock() {
    setState(() => _state = _AuthState.unlocked);
  }

  void _handleDataReset() {
    setState(() => _state = _AuthState.needsSetup);
  }

  @override
  Widget build(BuildContext context) {
    switch (_state) {
      case _AuthState.loading:
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      case _AuthState.needsSetup:
        return SetupScreen(onSetupComplete: _unlock);
      case _AuthState.locked:
        return LockScreen(onUnlocked: _unlock, onDataReset: _handleDataReset);
      case _AuthState.unlocked:
        return const MainShell();
    }
  }
}
