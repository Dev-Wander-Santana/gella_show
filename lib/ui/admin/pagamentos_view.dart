import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../comum/listas.dart';
import '../comum/listas_viewmodels.dart';
import '../comum/widgets.dart';
import 'novo_pagamento_view.dart';
import 'vendas_view.dart';

class PagamentosView extends StatelessWidget {
  const PagamentosView({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (c) => PagamentosListaViewModel(c.read(), c.read())..iniciar(),
        child: Consumer<PagamentosListaViewModel>(
          builder: (context, vm, _) => Scaffold(
            backgroundColor: Colors.transparent,
            floatingActionButton: FloatingActionButton.extended(
              heroTag: 'fab_pagamentos',
              icon: const Icon(Icons.add),
              label: const Text('Registrar pagamento'),
              onPressed: () =>
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const NovoPagamentoView())),
            ),
            body: Column(children: [
              BannerConexao(doCache: vm.doCache, pendente: vm.pendente),
              Expanded(
                child: LimiteLargura(
                  child: Column(children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: FiltroFuncionario(valor: vm.funcionarioId, aoMudar: vm.filtrar),
                    ),
                    Expanded(
                      child: EstadoView(
                        estado: vm.estado,
                        mensagemErro: vm.mensagemErro,
                        aoTentarDeNovo: vm.reiniciar,
                        mensagemVazio: 'Nenhum pagamento registrado.',
                        iconeVazio: Icons.payments_outlined,
                        conteudo: (_) => ListView.separated(
                          itemCount: vm.itens.length + 1,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, i) {
                            if (i == vm.itens.length) {
                              return BotaoCarregarMais(
                                  visivel: vm.temMais, carregando: vm.carregandoMais, aoTocar: vm.carregarMais);
                            }
                            final p = vm.itens[i];
                            return PagamentoTile(
                              pagamento: p,
                              aoTocar: () => mostrarDetalhesPagamento(
                                context,
                                p,
                                aoEditar: () => Navigator.push(
                                    context, MaterialPageRoute(builder: (_) => NovoPagamentoView(editar: p))),
                                aoExcluir: () => vm.excluir(p),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      );
}
