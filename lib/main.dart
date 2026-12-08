import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'state/ptw_controller.dart';
import 'theme/alstom_brand_theme.dart';
import 'ui/screens/home_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: AlstomPtwOnlineApp()));
}

class AlstomPtwOnlineApp extends ConsumerWidget {
  const AlstomPtwOnlineApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDarkMode = ref.watch(
      ptwControllerProvider.select((s) => s.isDarkMode),
    );

    return MaterialApp(
      title: 'ALSTOM · PTW Online',
      debugShowCheckedModeBanner: false,
      themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
      theme: AlstomBrandTheme.light(),
      darkTheme: AlstomBrandTheme.dark(),
      home: const HomeShell(),
    );
  }
}
