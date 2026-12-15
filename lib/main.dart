import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'core/logging/error_log.dart';
import 'domain/enr_link_policy.dart';
import 'state/ptw_controller.dart';
import 'theme/alstom_brand_theme.dart';
import 'ui/screens/enr_external_portal_screen.dart';
import 'ui/screens/home_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Fonts are bundled in assets/fonts/google so the app works on weak site
  // networks and never calls fonts.gstatic.com at runtime.
  GoogleFonts.config.allowRuntimeFetching = false;
  installGlobalErrorHandlers();
  runApp(const ProviderScope(child: AlstomPtwOnlineApp()));
}

/// Routes every uncaught framework / platform error to [ErrorLog] and shows a
/// neutral error widget instead of a raw exception.
void installGlobalErrorHandlers() {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    ErrorLog.record(
      'flutter:${details.library ?? 'framework'}',
      details.exception,
      details.stack,
    );
    previous?.call(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    ErrorLog.record('platform', error, stack);
    return true;
  };
  ErrorWidget.builder = (details) => const Material(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Something went wrong while showing this part of the screen. '
              'The error was logged.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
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
      // `#/enr-approve?stage=&no=&token=` opens ONLY the external portal, so a
      // link holder is not dropped into the internal app behind it.
      onGenerateInitialRoutes: (initialRoute) {
        final link = EnrLinkPolicy.parse(initialRoute);
        return [
          MaterialPageRoute<void>(
            settings: RouteSettings(name: link == null ? '/' : '/enr-approve'),
            builder: (_) =>
                link == null ? const HomeShell() : EnrDeepLinkGate(link: link),
          ),
        ];
      },
      onGenerateRoute: (settings) {
        final link = EnrLinkPolicy.parse(settings.name);
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) =>
              link == null ? const HomeShell() : EnrDeepLinkGate(link: link),
        );
      },
    );
  }
}

/// Resolves an external ENR link to its notice, then hands over to the portal,
/// which re-validates the token on every build and action.
class EnrDeepLinkGate extends ConsumerWidget {
  const EnrDeepLinkGate({super.key, required this.link});

  final EnrDeepLink link;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(ptwControllerProvider);
    if (state.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final enr = state.permits
        .where((p) => p.type.code == 'ENR' && p.number == link.number)
        .firstOrNull;
    if (enr == null) return const EnrLinkProblemScreen();
    return EnrExternalPortalScreen(
      enrPermitId: enr.id,
      stage: link.stage,
      token: link.token,
    );
  }
}
