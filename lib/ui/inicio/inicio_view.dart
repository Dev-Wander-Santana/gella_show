import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../dominio/regras/validacoes.dart';
import '../comum/widgets.dart';
import '../privacidade/politica_view.dart';
import '../tema.dart';
import 'login_viewmodel.dart';

const versaoApp = '1.1.0';

class InicioView extends StatelessWidget {
  const InicioView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Semantics(
                  label: 'Gella Show, picolés e sorvetes',
                  image: true,
                  child: Image.asset('assets/logo.png', height: 170, excludeFromSemantics: true),
                ),
                const SizedBox(height: 48),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  icon: const Icon(Icons.person),
                  label: const Text('Sou funcionário', style: TextStyle(fontSize: 17)),
                  onPressed: () => _abrir(context, const LoginFuncionarioView()),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  icon: const Icon(Icons.admin_panel_settings_outlined),
                  label: const Text('Sou administrador', style: TextStyle(fontSize: 17)),
                  onPressed: () => _abrir(context, const LoginAdminView()),
                ),
                const SizedBox(height: 24),
                TextButton(
                  onPressed: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => const PoliticaView())),
                  child: const Text('Política de Privacidade'),
                ),
                const Text('v$versaoApp',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Color(0xFF5F5F5F))),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  void _abrir(BuildContext context, Widget tela) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider(
          create: (c) => LoginViewModel(c.read(), c.read(), c.read()),
          child: tela,
        ),
      ),
    );
  }
}

class _ModeloLogin extends StatelessWidget {
  final String titulo;
  final List<Widget> campos;
  final VoidCallback aoEntrar;
  final List<Widget> extras;
  const _ModeloLogin(
      {required this.titulo, required this.campos, required this.aoEntrar, this.extras = const []});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<LoginViewModel>();
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: AutofillGroup(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Image.asset('assets/coracao.png', height: 72, excludeFromSemantics: true),
                const SizedBox(height: 16),
                Semantics(
                  header: true,
                  child: Text(titulo,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: corMarca)),
                ),
                const SizedBox(height: 24),
                ...campos,
                if (vm.erro != null) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(vm.erro!, style: TextStyle(color: Colors.red.shade800)),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: vm.carregando ? null : aoEntrar,
                  child: vm.carregando
                      ? const SizedBox(
                          width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Entrar', style: TextStyle(fontSize: 16)),
                ),
                ...extras,
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class LoginFuncionarioView extends StatefulWidget {
  const LoginFuncionarioView({super.key});
  @override
  State<LoginFuncionarioView> createState() => _LoginFuncionarioViewState();
}

class _LoginFuncionarioViewState extends State<LoginFuncionarioView> {
  final _pin = TextEditingController();
  bool _ocultar = true;

  Future<void> _entrar() async {
    final ok = await context.read<LoginViewModel>().entrarFuncionario(_pin.text);
    if (ok && mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ModeloLogin(
        titulo: 'Consultar minha conta',
        aoEntrar: _entrar,
        campos: [
          TextField(
            key: const Key('campo_pin'),
            controller: _pin,
            autofocus: true,
            obscureText: _ocultar,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)],
            decoration: InputDecoration(
              labelText: 'PIN de acesso',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _ocultar ? 'Mostrar PIN' : 'Ocultar PIN',
                icon: Icon(_ocultar ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _ocultar = !_ocultar),
              ),
            ),
            onSubmitted: (_) => _entrar(),
          ),
        ],
      );
}

class LoginAdminView extends StatefulWidget {
  const LoginAdminView({super.key});
  @override
  State<LoginAdminView> createState() => _LoginAdminViewState();
}

class _LoginAdminViewState extends State<LoginAdminView> {
  final _email = TextEditingController();
  final _senha = TextEditingController();
  final _form = GlobalKey<FormState>();

  Future<void> _entrar() async {
    if (!_form.currentState!.validate()) return;
    final ok = await context.read<LoginViewModel>().entrarAdmin(_email.text, _senha.text);
    if (ok && mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _google() async {
    final ok = await context.read<LoginViewModel>().entrarComGoogle();
    if (ok && mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _recuperar() async {
    final ctrl = TextEditingController(text: _email.text);
    final email = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Recuperar senha'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'E-mail cadastrado'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Enviar link')),
        ],
      ),
    );
    if (email == null || !mounted) return;
    final r = await context.read<LoginViewModel>().recuperarSenha(email);
    if (mounted) mostrarResultado(context, r);
  }

  @override
  void dispose() {
    _email.dispose();
    _senha.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ModeloLogin(
        titulo: 'Administrador',
        aoEntrar: _entrar,
        campos: [
          Form(
            key: _form,
            child: Column(children: [
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'E-mail', prefixIcon: Icon(Icons.mail_outline)),
                validator: Validacoes.email,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _senha,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration: const InputDecoration(labelText: 'Senha', prefixIcon: Icon(Icons.lock_outline)),
                validator: Validacoes.senha,
                onFieldSubmitted: (_) => _entrar(),
              ),
            ]),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: _recuperar, child: const Text('Esqueci minha senha')),
          ),
        ],
        extras: [
          const SizedBox(height: 16),
          const Row(children: [
            Expanded(child: Divider()),
            Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('ou')),
            Expanded(child: Divider()),
          ]),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: context.watch<LoginViewModel>().carregando ? null : _google,
            icon: const Icon(Icons.account_circle_outlined),
            label: const Text('Entrar com Google'),
          ),
        ],
      );
}
