import 'package:flutter/material.dart';

import '../features/auth/presentation/auth_gate.dart';
import 'cafe_theme.dart';

class CafeApp extends StatelessWidget {
  const CafeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'BrewFlow Cafe',
    debugShowCheckedModeBanner: false,
    theme: CafeTheme.light,
    home: const AuthGate(),
  );
}
