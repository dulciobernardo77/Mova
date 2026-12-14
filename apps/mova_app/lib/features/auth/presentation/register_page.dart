import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/session/session_controller.dart';
import '../../../design_system/brand.dart';
import '../../../design_system/mova_theme.dart';
import '../../../design_system/widgets.dart';
import '../data/auth_api.dart';

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();

  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final session = await ref.read(authApiProvider).register(
            email: _email.text,
            password: _password.text,
            displayName: _name.text,
            phone: _phone.text,
          );
      await ref.read(sessionProvider.notifier).adopt(session);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const MovaMark(),
                const SizedBox(height: 20),
                Text(
                  'Cria a tua\nconta MOVA',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(height: 1.05),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Leva menos de um minuto. Podes ajustar tudo mais tarde.',
                  style: TextStyle(color: MovaColors.textSecondary, fontSize: 14.5),
                ),
                const SizedBox(height: 26),
                if (_error != null) ...<Widget>[
                  MovaErrorBanner(message: _error!),
                  const SizedBox(height: 16),
                ],
                MovaField(
                  label: 'Nome',
                  controller: _name,
                  hint: 'Como queres ser tratado',
                  textInputAction: TextInputAction.next,
                  autofillHints: const <String>[AutofillHints.name],
                  validator: (value) => (value?.trim().length ?? 0) < 2
                      ? 'Introduz o teu nome'
                      : null,
                ),
                const SizedBox(height: 18),
                MovaField(
                  label: 'Email',
                  controller: _email,
                  hint: 'tu@exemplo.ao',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const <String>[AutofillHints.email],
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    if (email.isEmpty || !email.contains('@')) {
                      return 'Introduz um email válido';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 18),
                MovaField(
                  label: 'Telefone (opcional)',
                  controller: _phone,
                  hint: '923 456 789',
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  autofillHints: const <String>[AutofillHints.telephoneNumber],
                ),
                const SizedBox(height: 18),
                MovaField(
                  label: 'Palavra-passe',
                  controller: _password,
                  hint: 'Mínimo 8 caracteres',
                  obscure: true,
                  textInputAction: TextInputAction.done,
                  autofillHints: const <String>[AutofillHints.newPassword],
                  validator: (value) => (value ?? '').length < 8
                      ? 'Usa pelo menos 8 caracteres'
                      : null,
                ),
                const SizedBox(height: 26),
                MovaPrimaryButton(
                  label: 'Criar conta',
                  loading: _loading,
                  onPressed: _submit,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Ao criares conta aceitas os termos de utilização e a política de privacidade. '
                  'Os teus dados de saúde são privados por defeito.',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.5,
                    color: MovaColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: TextButton(
                    onPressed: () => context.pushReplacement('/login'),
                    child: const Text('Já tenho conta'),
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
