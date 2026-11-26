import 'package:flutter/material.dart';

import '../../servicos/auth_servico.dart';
import '../../widgets/comum.dart';
import '../../widgets/extrato_funcionario.dart';

/// Tela do funcionário: só consulta. Não lança nada.
class FuncionarioHome extends StatelessWidget {
  final String uid;
  const FuncionarioHome({super.key, required this.uid});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const LogoCabecalho(),
        actions: [
          TextButton.icon(
            onPressed: auth.sair,
            icon: const Icon(Icons.logout),
            label: const Text('Sair'),
          ),
        ],
      ),
      body: LimiteLargura(
        largura: 800,
        child: ExtratoFuncionario(funcionarioId: uid),
      ),
    );
  }
}
