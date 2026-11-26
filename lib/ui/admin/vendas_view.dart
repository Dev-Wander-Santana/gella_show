import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../comum/listas.dart';
import '../comum/listas_viewmodels.dart';
import '../comum/widgets.dart';
import 'funcionarios_viewmodel.dart';
import 'nova_venda_view.dart';

/// Filtro por funcionário (usa a própria ViewModel de funcionários).
class FiltroFuncionario extends StatelessWidget {
  final String? valor;
  final ValueChanged<String?> aoMudar;
  const FiltroFuncionario({super.key, required this.valor, required this.aoMudar});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (c) => FuncionariosViewModel(c.read())..iniciar(),
        child: Consumer<FuncionariosViewModel>(builder: (context, vm, _) {
          final existe = vm.todos.any((f) => f.id == valor);
          return DropdownButtonFormField<String?>(
            key: ValueKey('filtro_${valor ?? ''}_${vm.todos.length}'),
            initialValue: existe ? valor : null,
            isExpanded: true,
            decoration: const InputDecoration(
                labelText: 'Funcionário', prefixIcon: Icon(Icons.filter_list), isDense: true),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Todos')),
              for (final f in vm.todos) DropdownMenuItem<String?>(value: f.id, child: Text(f.nome)),
            ],
            onChanged: aoMudar,
          );
        }),
      );
}

class VendasView extends StatelessWidget {
  const VendasView({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (c) => VendasListaViewModel(c.read(), c.read())..iniciar(),
        child: Consumer<VendasListaViewModel>(
          builder: (context, vm, _) => Scaffold(
            backgroundColor: Colors.transparent,
            floatingActionButton: FloatingActionButton.extended(
              heroTag: 'fab_vendas',
              icon: const Icon(Icons.add),
              label: const Text('Nova venda'),
              onPressed: () =>
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const NovaVendaView())),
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
                        mensagemVazio: 'Nenhuma venda lançada.',
                        iconeVazio: Icons.shopping_bag_outlined,
                        conteudo: (_) => ListView.separated(
                          itemCount: vm.itens.length + 1,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, i) {
                            if (i == vm.itens.length) {
                              return BotaoCarregarMais(
                                  visivel: vm.temMais, carregando: vm.carregandoMais, aoTocar: vm.carregarMais);
                            }
                            final v = vm.itens[i];
                            return VendaTile(
                              venda: v,
                              aoTocar: () => mostrarDetalhesVenda(
                                context,
                                v,
                                aoEditar: () => Navigator.push(
                                    context, MaterialPageRoute(builder: (_) => NovaVendaView(editar: v))),
                                aoExcluir: () => vm.excluir(v),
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
