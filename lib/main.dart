import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'pages/home_page.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.load();
  runApp(ChangeNotifierProvider.value(value: state, child: const AnGuiApp()));
}

class AnGuiApp extends StatelessWidget {
  const AnGuiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '安规卡盒',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const HomePage(),
    );
  }
}
