import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'routes.dart';

class SignLearningApp extends StatelessWidget {
  const SignLearningApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sign Learning Lab',
      theme: AppTheme.lightTheme,
      routes: appRoutes(),
      initialRoute: '/',
    );
  }
}
