import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../comum/widgets.dart';
import '../inicio/portao_viewmodel.dart';
import '../privacidade/consentimento_view.dart';
import 'extrato_view.dart';

/// Tela do funcionário: só consulta. Não lança nada.
class FuncionarioHomeView extends StatelessWidget {
  final String uid;
  const FuncionarioHomeView({super.key, required this.uid});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const LogoCabecalho(),
          actions: [
            IconButton(
              tooltip: 'Configurações e privacidade',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ConfiguracoesView(podeExcluirConta: true))),
            ),
            TextButton.icon(
              onPressed: context.read<PortaoViewModel>().sair,
              icon: const Icon(Icons.logout),
              label: const Text('Sair'),
            ),
          ],
        ),
        body: LimiteLargura(largura: 800, child: ExtratoView(funcionarioId: uid)),
      );
}
