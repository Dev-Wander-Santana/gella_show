import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../servicos/auth_servico.dart';
import '../tema.dart';
import '../widgets/comum.dart';

class InicioTela extends StatelessWidget {
  const InicioTela({super.key});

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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset('assets/logo.png', height: 170),
                  const SizedBox(height: 48),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                    icon: const Icon(Icons.person),
                    label: const Text('Sou funcionário', style: TextStyle(fontSize: 17)),
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const LoginFuncionarioTela())),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                    icon: const Icon(Icons.admin_panel_settings_outlined),
                    label: const Text('Sou administrador', style: TextStyle(fontSize: 17)),
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const LoginAdminTela())),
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

class _ModeloLogin extends StatelessWidget {
  final String titulo;
  final List<Widget> campos;
  final bool carregando;
  final VoidCallback aoEntrar;
  const _ModeloLogin({
    required this.titulo,
    required this.campos,
    required this.carregando,
    required this.aoEntrar,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Image.asset('assets/coracao.png', height: 72),
                const SizedBox(height: 16),
                Text(titulo,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w700, color: corMarca)),
                const SizedBox(height: 24),
                ...campos,
                const SizedBox(height: 24),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: carregando ? null : aoEntrar,
                  child: carregando
                      ? const SizedBox(
                          width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Entrar', style: TextStyle(fontSize: 16)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LoginFuncionarioTela extends StatefulWidget {
  const LoginFuncionarioTela({super.key});
  @override
  State<LoginFuncionarioTela> createState() => _LoginFuncionarioTelaState();
}

class _LoginFuncionarioTelaState extends State<LoginFuncionarioTela> {
  final _pin = TextEditingController();
  bool _carregando = false;
  bool _ocultar = true;

  Future<void> _entrar() async {
    setState(() => _carregando = true);
    final ok = await executar(context, () => auth.entrarFuncionario(_pin.text));
    if (!mounted) return;
    setState(() => _carregando = false);
    if (ok) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _ModeloLogin(
      titulo: 'Consultar minha conta',
      carregando: _carregando,
      aoEntrar: _entrar,
      campos: [
        TextField(
          controller: _pin,
          autofocus: true,
          obscureText: _ocultar,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: 'PIN de acesso',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              icon: Icon(_ocultar ? Icons.visibility : Icons.visibility_off),
              onPressed: () => setState(() => _ocultar = !_ocultar),
            ),
          ),
          onSubmitted: (_) => _entrar(),
        ),
      ],
    );
  }
}

class LoginAdminTela extends StatefulWidget {
  const LoginAdminTela({super.key});
  @override
  State<LoginAdminTela> createState() => _LoginAdminTelaState();
}

class _LoginAdminTelaState extends State<LoginAdminTela> {
  final _email = TextEditingController();
  final _senha = TextEditingController();
  bool _carregando = false;

  Future<void> _entrar() async {
    setState(() => _carregando = true);
    final ok = await executar(context, () => auth.entrarAdmin(_email.text, _senha.text));
    if (!mounted) return;
    setState(() => _carregando = false);
    if (ok) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  void dispose() {
    _email.dispose();
    _senha.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _ModeloLogin(
      titulo: 'Administrador',
      carregando: _carregando,
      aoEntrar: _entrar,
      campos: [
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
              labelText: 'E-mail', prefixIcon: Icon(Icons.mail_outline)),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _senha,
          obscureText: true,
          decoration: const InputDecoration(
              labelText: 'Senha', prefixIcon: Icon(Icons.lock_outline)),
          onSubmitted: (_) => _entrar(),
        ),
      ],
    );
  }
}
