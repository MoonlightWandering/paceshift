import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:paceshift/app/router.dart';
import 'package:paceshift/app/theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Firebase init failed: $e');
  }
  await Hive.initFlutter();
  await Hive.openBox('today_tasks');
  await Hive.openBox('user_prefs');
  runApp(const ProviderScope(child: PaceShiftApp()));
}

class PaceShiftApp extends StatelessWidget {
  const PaceShiftApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'PaceShift',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      routerConfig: appRouter,
    );
  }
}
