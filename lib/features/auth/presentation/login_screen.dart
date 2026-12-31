import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/premium.dart';
import '../../../core/errors/app_exception.dart';
import '../../application/presentation/register_wizard_screen.dart';
import 'auth_providers.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _useInsuranceId = true;
  bool _resetting = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_resetting ||
        ref.read(authControllerProvider).isLoading ||
        !_formKey.currentState!.validate()) {
      return;
    }
    final notifier = ref.read(authControllerProvider.notifier);
    if (_useInsuranceId) {
      await notifier.signInWithInsuranceId(
        insuranceId: _identifierController.text,
        password: _passwordController.text,
      );
    } else {
      await notifier.signInWithEmail(
        email: _identifierController.text,
        password: _passwordController.text,
      );
    }
  }

  Future<void> _showResetDialog() async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => _ResetPage(
          byId: _useInsuranceId,
          initial: _identifierController.text,
        ),
      ),
    );
    if (result == null || !mounted) return;

    setState(() => _resetting = true);
    try {
      final msg = await ref
          .read(authControllerProvider.notifier)
          .resetPassword(byInsuranceId: _useInsuranceId, identifier: result);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mapErrorToMessage(e))));
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading || _resetting;
    final theme = Theme.of(context);

    return Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: SingleChildScrollView(
            child: Column(
              children: [
                AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle.light,
                  child: Stack(
                    children: [
                      SizedBox(
                        height: MediaQuery.sizeOf(context).height < 700
                            ? 140
                            : (MediaQuery.sizeOf(context).height * .43)
                                  .clamp(260, 410)
                                  .toDouble(),
                        width: double.infinity,
                        child: Image.asset(
                          'assets/brand/hero.png',
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, .72),
                          cacheWidth: 1122,
                          excludeFromSemantics: true,
                        ),
                      ),
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: const [0, .38, .83, 1],
                              colors: [
                                const Color(0xee061126),
                                const Color(0x55061328),
                                Colors.transparent,
                                theme.scaffoldBackgroundColor,
                              ],
                            ),
                          ),
                        ),
                      ),
                      SafeArea(
                        bottom: false,
                        child: Center(
                          child: Column(
                            children: [
                              const SizedBox(height: 8),
                              Image.asset(
                                'assets/brand/shield.png',
                                width: MediaQuery.sizeOf(context).height < 700
                                    ? 50
                                    : 78,
                                cacheWidth: 280,
                                excludeFromSemantics: true,
                              ),
                              Text(
                                'Cairo Auto Shield',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: Colors.white,
                                  shadows: const [Shadow(blurRadius: 8)],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Welcome back',
                            style: theme.textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 16),
                          LayoutBuilder(
                            builder: (context, box) {
                              final stacked =
                                  box.maxWidth <
                                  MediaQuery.textScalerOf(context).scale(254);
                              Widget option(bool byId) {
                                final label = Text(
                                  byId ? 'Insurance ID' : 'Email',
                                );
                                void choose() {
                                  if (_useInsuranceId == byId) return;
                                  ref
                                      .read(authControllerProvider.notifier)
                                      .clearError();
                                  setState(() {
                                    _useInsuranceId = byId;
                                    _identifierController.clear();
                                    _passwordController.clear();
                                  });
                                }

                                final selected = byId == _useInsuranceId;
                                final button = Semantics(
                                  selected: selected,
                                  child: selected
                                      ? FilledButton(
                                          onPressed: isLoading ? null : choose,
                                          child: label,
                                        )
                                      : TextButton(
                                          onPressed: isLoading ? null : choose,
                                          child: label,
                                        ),
                                );
                                return stacked
                                    ? button
                                    : Expanded(child: button);
                              }

                              return Card(
                                child: stacked
                                    ? Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [option(true), option(false)],
                                      )
                                    : Row(
                                        children: [option(true), option(false)],
                                      ),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _useInsuranceId
                                ? 'Active customers: sign in with your Insurance ID'
                                : 'Pending customers, Company & Trucks: sign in with email',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            controller: _identifierController,
                            keyboardType: _useInsuranceId
                                ? TextInputType.text
                                : TextInputType.emailAddress,
                            textCapitalization: _useInsuranceId
                                ? TextCapitalization.characters
                                : TextCapitalization.none,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: _useInsuranceId
                                  ? 'Insurance ID'
                                  : 'Email',
                              hintText: _useInsuranceId ? 'INS-XXXXXXXX' : null,
                              prefixIcon: Icon(
                                _useInsuranceId
                                    ? Icons.badge_outlined
                                    : Icons.email_outlined,
                              ),
                            ),
                            validator: (v) {
                              final val = v?.trim() ?? '';
                              if (val.isEmpty) {
                                return _useInsuranceId
                                    ? 'Enter your Insurance ID'
                                    : 'Enter your email address';
                              }
                              if (!_useInsuranceId && !val.contains('@')) {
                                return 'Enter a valid email address';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Show password'
                                    : 'Hide password',
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (v) {
                              if (v == null || v.isEmpty) {
                                return 'Enter your password';
                              }
                              return null;
                            },
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: isLoading ? null : _showResetDialog,
                              child: const Text('Forgot Password?'),
                            ),
                          ),
                          if (authState.hasError) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.errorContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                mapErrorToMessage(authState.error!),
                                style: TextStyle(
                                  color: theme.colorScheme.onErrorContainer,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          PrimaryAction(
                            'Sign In',
                            busy: isLoading,
                            onTap: _submit,
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: isLoading
                                ? null
                                : () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const RegisterWizardScreen(),
                                    ),
                                  ),
                            child: const Text('Apply for insurance'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ResetPage extends StatefulWidget {
  const _ResetPage({required this.byId, required this.initial});
  final bool byId;
  final String initial;
  @override
  State<_ResetPage> createState() => _ResetPageState();
}

class _ResetPageState extends State<_ResetPage> {
  final form = GlobalKey<FormState>();
  late String value = widget.initial;
  @override
  Widget build(BuildContext context) {
    final label = widget.byId ? 'Insurance ID' : 'Email address';
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Brand()),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: form,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Icon(
                            Icons.key_outlined,
                            size: 68,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'Reset password',
                            style: theme.textTheme.headlineSmall,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Enter your $label to request a reset link.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),
                          TextFormField(
                            initialValue: value,
                            onChanged: (v) => value = v,
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Enter your $label'
                                : null,
                            decoration: InputDecoration(
                              labelText: label,
                              prefixIcon: Icon(
                                widget.byId
                                    ? Icons.badge_outlined
                                    : Icons.email_outlined,
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          PrimaryAction(
                            'Send reset link',
                            onTap: () async {
                              if (form.currentState!.validate()) {
                                Navigator.pop(context, value.trim());
                              }
                            },
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Back to sign in'),
                          ),
                        ],
                      ),
                    ),
                    Image.asset(
                      'assets/brand/cairo.png',
                      excludeFromSemantics: true,
                      cacheWidth: 1200,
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
