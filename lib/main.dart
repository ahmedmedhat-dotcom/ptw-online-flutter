import 'dart:ui';

import 'package:flutter/material.dart' hide Text, TextField;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/i18n/tr_widgets.dart';
import 'core/config/backend_config.dart';
import 'core/logging/error_log.dart';
import 'data/remote/ptw_backend.dart';
import 'data/repositories/permit_repository.dart';
import 'domain/access_policy.dart';
import 'domain/enr_link_policy.dart';
import 'state/ptw_controller.dart';
import 'theme/alstom_brand_theme.dart';
import 'ui/screens/enr_external_portal_screen.dart';
import 'ui/screens/home_shell.dart';
import 'ui/screens/sign_in_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Before anything reads the device storage.
  if (BackendConfig.isSharedDemo) {
    SharedPreferences.setPrefix(BackendConfig.demoStoragePrefix);
  }
  // Fonts are bundled in assets/fonts/google so the app works on weak site
  // networks and never calls fonts.gstatic.com at runtime.
  GoogleFonts.config.allowRuntimeFetching = false;
  installGlobalErrorHandlers();
  if (BackendConfig.isRemote) {
    await Supabase.initialize(
      url: BackendConfig.supabaseUrl,
      publishableKey: BackendConfig.supabaseKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        // Sign-in is email + password; the URL hash is the app's own router
        // (e.g. #/enr-approve), never an auth callback.
        detectSessionInUri: false,
      ),
    );
  }
  runApp(const ProviderScope(child: AlstomPtwOnlineApp()));
}

/// Shows app-wide messages (server refusals, access errors) from anywhere.
final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Message for errors the user must see (nothing was saved), else null.
String? userFacingMessage(Object error) => switch (error) {
      BackendRejected(status: 409) =>
        'Not saved: this permit was changed by someone else. The latest '
            'version is now shown — check it and try again.',
      BackendRejected(status: 401) => 'Session expired. Sign in again.',
      BackendRejected(status: 0) =>
        'Not saved: no connection to the PTW server. Try again when online.',
      BackendRejected e => 'Not saved: ${e.message}',
      PermitStoreFull() =>
        'Not saved: this device\'s storage is full (mostly photos). Export a '
            'JSON backup from the menu now. Your earlier data is safe.',
      PtwActionBlocked e => 'Not saved: ${e.message}',
      PtwAccessDenied e => 'Not allowed: ${e.role.label} cannot ${e.action}.',
      _ => null,
    };

void _showUserFacing(Object error) {
  final msg = userFacingMessage(error);
  if (msg == null) return;
  rootMessengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

/// Routes every uncaught framework / platform error to [ErrorLog] and shows a
/// neutral error widget instead of a raw exception. Refused actions (server or
/// role checks) are also shown to the user, since nothing was saved.
void installGlobalErrorHandlers() {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    ErrorLog.record(
      'flutter:${details.library ?? 'framework'}',
      details.exception,
      details.stack,
    );
    _showUserFacing(details.exception);
    previous?.call(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    ErrorLog.record('platform', error, stack);
    _showUserFacing(error);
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

/// Arabic letters come from the bundled font (no download at run time); letter
/// spacing is off in Arabic, where letters are joined.
ThemeData _withArabic(ThemeData t, bool isArabic) => t.copyWith(
      textTheme: t.textTheme.apply(
        fontFamilyFallback: const [kArabicFont],
        letterSpacingFactor: isArabic ? 0 : 1,
      ),
    );

class AlstomPtwOnlineApp extends ConsumerWidget {
  const AlstomPtwOnlineApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDarkMode = ref.watch(
      ptwControllerProvider.select((s) => s.isDarkMode),
    );

    final isArabic =
        ref.watch(ptwControllerProvider.select((s) => s.isArabic));

    return MaterialApp(
      locale: Locale(isArabic ? 'ar' : 'en'),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      title: 'ALSTOM · PTW Online',
      scaffoldMessengerKey: rootMessengerKey,
      debugShowCheckedModeBanner: false,
      themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
      theme: _withArabic(AlstomBrandTheme.light(), isArabic),
      darkTheme: _withArabic(AlstomBrandTheme.dark(), isArabic),
      // `#/enr-approve?stage=&no=&token=` opens ONLY the external portal, so a
      // link holder is not dropped into the internal app behind it.
      onGenerateInitialRoutes: (initialRoute) {
        final link = EnrLinkPolicy.parse(initialRoute);
        return [
          MaterialPageRoute<void>(
            settings: RouteSettings(name: link == null ? '/' : '/enr-approve'),
            builder: (_) =>
                link == null ? const AppHome() : EnrDeepLinkGate(link: link),
          ),
        ];
      },
      onGenerateRoute: (settings) {
        final link = EnrLinkPolicy.parse(settings.name);
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) =>
              link == null ? const AppHome() : EnrDeepLinkGate(link: link),
        );
      },
    );
  }
}

/// Sign-in screen in server mode until an active account is loaded;
/// otherwise the main app.
class AppHome extends ConsumerWidget {
  const AppHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(ptwControllerProvider.select((s) => s.loading));
    final needsSignIn =
        ref.watch(ptwControllerProvider.select((s) => s.needsSignIn));
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return needsSignIn ? const SignInScreen() : const HomeShell();
  }
}

/// Resolves an external ENR link to its notice, then hands over to the portal,
/// which re-validates the token on every build and action. In server mode the
/// link is checked by the server first (the engineer has no account).
class EnrDeepLinkGate extends ConsumerStatefulWidget {
  const EnrDeepLinkGate({super.key, required this.link});

  final EnrDeepLink link;

  @override
  ConsumerState<EnrDeepLinkGate> createState() => _EnrDeepLinkGateState();
}

class _EnrDeepLinkGateState extends ConsumerState<EnrDeepLinkGate> {
  bool _checking = BackendConfig.isRemote;
  bool _expired = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (_checking) _openRemote();
  }

  Future<void> _openRemote() async {
    final ctrl = ref.read(ptwControllerProvider.notifier);
    try {
      await ctrl.openExternalEnr(
        number: widget.link.number,
        stage: widget.link.stage,
        token: widget.link.token,
      );
    } on BackendRejected catch (e) {
      _expired = e.status == 410;
      _failed = true;
    } catch (e, st) {
      ErrorLog.record('enr.link.open', e, st);
      _failed = true;
    }
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ptwControllerProvider);
    if (state.loading || _checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_failed) return EnrLinkProblemScreen(expired: _expired);
    final link = widget.link;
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
