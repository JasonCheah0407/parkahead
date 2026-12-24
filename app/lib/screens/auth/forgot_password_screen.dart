import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/haptics.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/motion.dart';
import 'reset_password_screen.dart';

/// Step 1 of "forgot password": enter the email and ask for a code
class ForgotPasswordScreen extends StatefulWidget {
  final String initialEmail;
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _email = TextEditingController(text: widget.initialEmail);
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) {
      Haptics.error();
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final email = _email.text.trim();
    final err = await context.read<AuthProvider>().requestPasswordReset(email);
    if (!mounted) return;
    setState(() => _loading = false);
    if (err != null) {
      Haptics.error();
      setState(() => _error = err);
      return;
    }
    Haptics.tap();
    // The same screen follows whether or not the email has an account
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResetPasswordScreen(email: email)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot password')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RiseIn(
                      index: 0,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          'Enter the email you registered with. We will send you a 6-digit code to set a new password.',
                          style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ),
                    ),
                    RiseIn(
                      index: 1,
                      child: Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextFormField(
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                autofillHints: const [AutofillHints.email],
                                decoration: const InputDecoration(
                                  labelText: 'Email',
                                  prefixIcon: Icon(Icons.mail_outline),
                                ),
                                validator: (v) =>
                                    (v == null || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()))
                                        ? 'Enter a valid email'
                                        : null,
                                onFieldSubmitted: (_) => _loading ? null : _send(),
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 14),
                                _ErrorBox(message: _error!),
                              ],
                              const SizedBox(height: 20),
                              FilledButton(
                                onPressed: _loading ? null : _send,
                                child: _loading
                                    ? SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2.4, color: theme.colorScheme.onPrimary))
                                    : const Text('Send code'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    RiseIn(
                      index: 2,
                      child: TextButton(
                        // Already have a code (for example from a minute ago): go straight to entering it
                        onPressed: () {
                          if (_formKey.currentState!.validate()) {
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => ResetPasswordScreen(email: _email.text.trim())),
                            );
                          }
                        },
                        child: const Text('I already have a code'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  final String message;
  const _ErrorBox({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: theme.colorScheme.onErrorContainer),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: TextStyle(color: theme.colorScheme.onErrorContainer))),
        ],
      ),
    );
  }
}
