import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../comum/formato.dart';
import '../comum/widgets.dart';
import 'produtos_viewmodel.dart';

/// Registro de atividades (somente leitura; ninguém pode alterar ou apagar).
class AtividadesView extends StatelessWidget {
  const AtividadesView({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (c) => AtividadesViewModel(c.read(), c.read())..iniciar(),
        child: Consumer<AtividadesViewModel>(
          builder: (context, vm, _) => Scaffold(
            appBar: AppBar(title: const Text('Registro de atividades')),
            body: Column(children: [
              BannerConexao(doCache: vm.doCache, pendente: vm.pendente),
              Expanded(
                child: EstadoView(
                  estado: vm.estado,
                  mensagemErro: vm.mensagemErro,
                  aoTentarDeNovo: vm.reiniciar,
                  mensagemVazio: 'Nenhuma atividade registrada.',
                  iconeVazio: Icons.history,
                  conteudo: (_) => LimiteLargura(
                    largura: 900,
                    child: ListView.separated(
                      itemCount: vm.itens.length + 1,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        if (i == vm.itens.length) {
                          return BotaoCarregarMais(
                              visivel: vm.temMais, carregando: vm.carregandoMais, aoTocar: vm.carregarMais);
                        }
                        final a = vm.itens[i];
                        return ListTile(
                          leading: const Icon(Icons.history),
                          title: Text('${AtividadesViewModel.descreverAcao(a.acao)} · ${a.entidade}'),
                          subtitle: Text([
                            vm.quem(a),
                            a.data == null ? 'enviando…' : dataHora(a.data!),
                            if (a.detalhe.isNotEmpty) a.detalhe,
                          ].join(' · ')),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}
