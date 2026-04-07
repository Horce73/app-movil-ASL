import 'package:flutter/material.dart';

import '../features/home/presentation/screens/main_shell_screen.dart';

Map<String, WidgetBuilder> appRoutes() {
  return {'/': (context) => const MainShellScreen()};
}
