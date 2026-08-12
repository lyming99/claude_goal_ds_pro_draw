import 'package:flutter/material.dart';

import 'home_page.dart';

void main() {
  runApp(const WenzDrawExampleApp());
}

/// wenz_draw 无限画布 SDK 示例应用。
class WenzDrawExampleApp extends StatelessWidget {
  const WenzDrawExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'wenz_draw 无限画布',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1A73E8)),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}
