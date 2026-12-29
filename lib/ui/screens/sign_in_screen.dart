import 'package:flutter/material.dart' hide Text, TextField;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/tr_widgets.dart';
import '../../core/logging/error_log.dart';
import '../../data/remote/ptw_backend.dart';
import '../../state/ptw_controller.dart';
import '../../theme/alstom_brand_theme.dart';
import '../widgets/alstom_widgets.dart';

/// Server mode sign-in. Accounts, company and roles are created by the PTW
/// admin; there is no public sign-up.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    if (!email.contains('@') || _password.text.isEmpty) {
      setState(() => _error = 'Enter your work email and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(ptwControllerProvider.notifier)
          .signIn(email: email, password: _password.text);
    } on BackendRejected catch (e) {
      _error = e.message;
    } catch (e, st) {
      ErrorLog.record('auth.signIn', e, st);
      _error = 'Could not reach the PTW server. Check the connection.';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final notice =
        ref.watch(ptwControllerProvider.select((s) => s.storageError));
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AlstomColors.primaryNavy,
        foregroundColor: AlstomColors.white,
        title: const Text('ALSTOM · PTW Online'),
        actions: const [LanguageButton(color: AlstomColors.white)],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AlstomSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Sign in', style: tt.headlineSmall),
                  const SizedBox(height: AlstomSpacing.sm),
                  Text(
                    'Use the account your PTW admin created for you. Your company and roles come from that account.',
                    style: tt.bodySmall,
                  ),
                  const SizedBox(height: AlstomSpacing.lg),
                  if (notice != null) ...[
                    AlstomBanner(
                        tone: AlstomBannerTone.warning, child: Text(notice)),
                    const SizedBox(height: AlstomSpacing.md),
                  ],
                  TextField(
                    controller: _email,
                    enabled: !_busy,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [
                      AutofillHints.username,
                      AutofillHints.email
                    ],
                    decoration: const InputDecoration(labelText: 'Work email'),
                  ),
                  const SizedBox(height: AlstomSpacing.md),
                  TextField(
                    controller: _password,
                    enabled: !_busy,
                    obscureText: true,
                    autofillHints: const [AutofillHints.password],
                    decoration: const InputDecoration(labelText: 'Password'),
                    onSubmitted: (_) => _submit(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AlstomSpacing.md),
                    AlstomBanner(
                        tone: AlstomBannerTone.warning, child: Text(_error!)),
                  ],
                  const SizedBox(height: AlstomSpacing.lg),
                  ElevatedButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Sign in'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
