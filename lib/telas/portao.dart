import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../servicos/auth_servico.dart';
import '../servicos/repositorio.dart';
import '../util/formato.dart';
import '../widgets/comum.dart';
import 'admin/admin_home.dart';
import 'funcionario/funcionario_home.dart';
import 'inicio_tela.dart';

/// Decide qual tela mostrar conforme quem está logado.
class Portao extends StatelessWidget {
  const Portao({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, s) {
        if (s.connectionState == ConnectionState.waiting) return const TelaCarregando();
        final usuario = s.data;
        if (usuario == null) return const InicioTela();
        return FutureBuilder<bool>(
          key: ValueKey(usuario.uid),
          future: repo.ehAdmin(usuario.uid),
          builder: (context, a) {
            if (a.hasError) {
              return Scaffold(
                body: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Mensagem(mensagemDe(a.error!), icone: Icons.cloud_off),
                    FilledButton(onPressed: auth.sair, child: const Text('Voltar')),
                  ]),
                ),
              );
            }
            if (!a.hasData) return const TelaCarregando();
            return a.data! ? const AdminHome() : FuncionarioHome(uid: usuario.uid);
          },
        );
      },
    );
  }
}
