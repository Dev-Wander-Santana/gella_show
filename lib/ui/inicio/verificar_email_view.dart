import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../comum/widgets.dart';
import 'login_viewmodel.dart';

class VerificarEmailView extends StatelessWidget {
  final Future<void> Function() aoVerificar;
  const VerificarEmailView({super.key, required this.aoVerificar});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (c) => VerificarEmailViewModel(c.read()),
        child: _Conteudo(aoVerificar),
      );
}

class _Conteudo extends StatelessWidget {
  final Future<void> Function() aoVerificar;
  const _Conteudo(this.aoVerificar);

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<VerificarEmailViewModel>();
    return Scaffold(
      appBar: AppBar(title: const LogoCabecalho()),
      body: Mensagem(
        'Confirme seu e-mail para continuar.\n\n'
        'Enviamos um link para ${vm.email ?? 'o seu e-mail'}. Abra o link e depois toque em '
        '"Já confirmei".',
        icone: Icons.mark_email_unread_outlined,
        acao: Wrap(spacing: 12, runSpacing: 8, alignment: WrapAlignment.center, children: [
          FilledButton.icon(
            onPressed: vm.carregando
                ? null
                : () async {
                    final ok = await vm.confirmar();
                    if (!context.mounted) return;
                    if (ok) {
                      await aoVerificar();
                    } else {
                      mostrarAviso(context, 'Ainda não foi confirmado. Abra o link do e-mail.', erro: true);
                    }
                  },
            icon: const Icon(Icons.check),
            label: const Text('Já confirmei'),
          ),
          OutlinedButton.icon(
            onPressed: () async => mostrarResultado(context, await vm.reenviar()),
            icon: const Icon(Icons.send),
            label: const Text('Reenviar e-mail'),
          ),
          TextButton(onPressed: vm.sair, child: const Text('Sair')),
        ]),
      ),
    );
  }
}
