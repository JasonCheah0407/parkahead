import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/haptics.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/motion.dart';

/// Step 2 of "forgot password": the emailed code and the new password
class ResetPasswordScreen extends StatefulWidget {
  final String email;
  const ResetPasswordScreen({super.key, required this.email});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  static const resendSeconds = 60; // the server will not send another code sooner than this

  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;
  String? _notice;

  Timer? _timer;
  int _wait = resendSeconds; // seconds until "Send a new code" works

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _wait = resendSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _wait = _wait > 0 ? _wait - 1 : 0);
      if (_wait == 0) t.cancel();
    });
  }

  Future<void> _resend() async {
    setState(() {
      _error = null;
      _notice = null;
    });
    final err = await context.read<AuthProvider>().requestPasswordReset(widget.email);
    if (!mounted) return;
    if (err == null) {
      setState(() => _notice = 'A new code is on its way. Only the newest code works.');
      _startCountdown();
    } else {
      Haptics.error();
      setState(() => _error = err);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      Haptics.error();
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _notice = null;
    });
    final err = await context
        .read<AuthProvider>()
        .resetPassword(widget.email, _code.text.trim(), _password.text);
    if (!mounted) return;
    if (err == null) {
      Haptics.success();
      // Say it on the login screen, which is what the user lands on
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password changed. Please log in with your new password.')),
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      Haptics.error();
      setState(() {
        _loading = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Set a new password')),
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
                        child: Text.rich(
                          TextSpan(children: [
                            const TextSpan(text: 'If '),
                            TextSpan(text: widget.email, style: const TextStyle(fontWeight: FontWeight.w600)),
                            const TextSpan(
                                text: ' has an account, a 6-digit code is on its way. It works for 15 minutes. Check your spam folder too.'),
                          ]),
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
                                controller: _code,
                                keyboardType: TextInputType.number,
                                autofillHints: const [AutofillHints.oneTimeCode],
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(6),
                                ],
                                textAlign: TextAlign.center,
                                style: theme.textTheme.headlineSmall?.copyWith(letterSpacing: 8, fontWeight: FontWeight.w600),
                                decoration: const InputDecoration(
                                  labelText: '6-digit code',
                                  counterText: '',
                                  floatingLabelBehavior: FloatingLabelBehavior.always,
                                  floatingLabelAlignment: FloatingLabelAlignment.center,
                                  hintText: '000000',
                                ),
                                validator: (v) => (v == null || v.trim().length != 6) ? 'Enter the 6-digit code' : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _password,
                                obscureText: _obscure,
                                autofillHints: const [AutofillHints.newPassword],
                                decoration: InputDecoration(
                                  labelText: 'New password',
                                  helperText: 'At least 8 characters',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    tooltip: _obscure ? 'Show password' : 'Hide password',
                                    icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                                    onPressed: () => setState(() => _obscure = !_obscure),
                                  ),
                                ),
                                validator: (v) => (v == null || v.length < 8)
                                    ? 'Password must be at least 8 characters'
                                    : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _confirm,
                                obscureText: _obscure,
                                decoration: const InputDecoration(
                                  labelText: 'Confirm new password',
                                  prefixIcon: Icon(Icons.lock_outline),
                                ),
                                validator: (v) => v != _password.text ? 'Passwords do not match' : null,
                                onFieldSubmitted: (_) => _loading ? null : _submit(),
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 14),
                                _Box(message: _error!, error: true),
                              ],
                              if (_notice != null) ...[
                                const SizedBox(height: 14),
                                _Box(message: _notice!, error: false),
                              ],
                              const SizedBox(height: 20),
                              FilledButton(
                                onPressed: _loading ? null : _submit,
                                child: _loading
                                    ? SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2.4, color: theme.colorScheme.onPrimary))
                                    : const Text('Reset password'),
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
                        onPressed: (_wait == 0 && !_loading) ? _resend : null,
                        child: Text(_wait == 0 ? 'Send a new code' : 'Send a new code in ${_wait}s'),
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

class _Box extends StatelessWidget {
  final String message;
  final bool error;
  const _Box({required this.message, required this.error});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = error ? scheme.errorContainer : scheme.primaryContainer;
    final fg = error ? scheme.onErrorContainer : scheme.onPrimaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(error ? Icons.error_outline : Icons.check_circle_outline, color: fg),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: TextStyle(color: fg))),
        ],
      ),
    );
  }
}
