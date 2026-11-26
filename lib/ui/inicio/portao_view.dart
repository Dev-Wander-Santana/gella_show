import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../admin/admin_home_view.dart';
import '../comum/widgets.dart';
import '../funcionario/funcionario_home_view.dart';
import '../privacidade/consentimento_view.dart';
import 'inicio_view.dart';
import 'portao_viewmodel.dart';
import 'verificar_email_view.dart';

/// Primeira tela: escolhe o destino conforme a PortaoViewModel.
class PortaoView extends StatelessWidget {
  const PortaoView({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PortaoViewModel>();
    return switch (vm.destino) {
      Destino.carregando => const TelaCarregando(),
      Destino.inicio => const InicioView(),
      Destino.verificarEmail => VerificarEmailView(aoVerificar: vm.reavaliar),
      Destino.consentimento => ConsentimentoView(aoConcluir: vm.reavaliar),
      Destino.admin => const AdminHomeView(),
      Destino.funcionario => FuncionarioHomeView(uid: vm.uid!),
      Destino.semAcesso => _TelaAviso(
          texto: 'Esta conta não tem acesso ao Gella Show.\n'
              'Se você é funcionário, entre com o seu PIN de acesso.',
          icone: Icons.no_accounts,
          aoSair: vm.sair,
        ),
      Destino.erro => _TelaAviso(
          texto: vm.mensagemErro,
          icone: Icons.cloud_off,
          aoSair: vm.sair,
          aoTentar: vm.reavaliar,
        ),
    };
  }
}

class _TelaAviso extends StatelessWidget {
  final String texto;
  final IconData icone;
  final Future<void> Function() aoSair;
  final Future<void> Function()? aoTentar;
  const _TelaAviso({required this.texto, required this.icone, required this.aoSair, this.aoTentar});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Mensagem(
          texto,
          icone: icone,
          acao: Wrap(spacing: 12, children: [
            if (aoTentar != null)
              FilledButton.icon(
                  onPressed: aoTentar, icon: const Icon(Icons.refresh), label: const Text('Tentar de novo')),
            OutlinedButton.icon(onPressed: aoSair, icon: const Icon(Icons.logout), label: const Text('Sair')),
          ]),
        ),
      );
}
