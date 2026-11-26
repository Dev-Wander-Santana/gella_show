import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../admin/nova_venda_view.dart';
import '../admin/novo_pagamento_view.dart';
import '../comum/formato.dart';
import '../comum/listas.dart';
import '../comum/listas_viewmodels.dart';
import '../comum/widgets.dart';
import '../tema.dart';

/// Resumo + abas Devendo / Compras / Pagamentos de um funcionário.
/// Usado na tela do próprio funcionário e no detalhe do administrador.
class ExtratoView extends StatelessWidget {
  final String funcionarioId;
  final bool modoAdmin;
  const ExtratoView({super.key, required this.funcionarioId, this.modoAdmin = false});

  @override
  Widget build(BuildContext context) => MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (c) => FuncionarioViewModel(c.read(), funcionarioId)..iniciar()),
          ChangeNotifierProvider(create: (c) => PendenciasViewModel(c.read(), funcionarioId)..iniciar()),
          ChangeNotifierProvider(
              create: (c) => VendasListaViewModel(c.read(), c.read(), funcionarioId: funcionarioId)..iniciar()),
          ChangeNotifierProvider(
              create: (c) => PagamentosListaViewModel(c.read(), c.read(), funcionarioId: funcionarioId)..iniciar()),
        ],
        child: _Extrato(modoAdmin: modoAdmin),
      );
}

class _Extrato extends StatelessWidget {
  final bool modoAdmin;
  const _Extrato({required this.modoAdmin});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<FuncionarioViewModel>();
    return EstadoView(
      estado: vm.estado,
      mensagemErro: vm.mensagemErro,
      aoTentarDeNovo: vm.iniciar,
      mensagemVazio: 'Cadastro não encontrado.',
      conteudo: (_) {
        final f = vm.funcionario!;
        if (!f.ativo && !modoAdmin) {
          return const Mensagem('Seu acesso foi desativado. Fale com o administrador.', icone: Icons.block);
        }
        return DefaultTabController(
          length: 3,
          child: Column(children: [
            BannerConexao(doCache: vm.doCache, pendente: vm.pendente),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (!modoAdmin)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Semantics(
                      header: true,
                      child: Text('Olá, ${f.nome.split(' ').first}!',
                          style: Theme.of(context).textTheme.headlineSmall),
                    ),
                  ),
                GradeCartoes(colunasLargo: 3, filhos: [
                  CartaoValor(
                    titulo: modoAdmin ? 'Deve' : 'Você deve',
                    valor: reais(f.saldoCentavos),
                    detalhe: '${f.unidadesPendentes} unidades',
                    icone: Icons.account_balance_wallet_outlined,
                    destaque: true,
                  ),
                  CartaoValor(titulo: 'Já comprou', valor: reais(f.compradoCentavos), icone: Icons.icecream),
                  CartaoValor(
                      titulo: 'Já pagou', valor: reais(f.pagoCentavos), icone: Icons.check_circle_outline),
                ]),
              ]),
            ),
            const TabBar(tabs: [Tab(text: 'Devendo'), Tab(text: 'Compras'), Tab(text: 'Pagamentos')]),
            Expanded(
              child: TabBarView(children: [
                const _AbaDevendo(),
                _AbaCompras(modoAdmin: modoAdmin),
                _AbaPagamentos(modoAdmin: modoAdmin),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

class _AbaDevendo extends StatelessWidget {
  const _AbaDevendo();
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PendenciasViewModel>();
    return EstadoView(
      estado: vm.estado,
      mensagemErro: vm.mensagemErro,
      aoTentarDeNovo: vm.iniciar,
      mensagemVazio: 'Tudo pago! Nenhuma pendência.',
      iconeVazio: Icons.check_circle_outline,
      conteudo: (_) => ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        for (final g in vm.grupos)
          ListTile(
            title: Text(g.nome),
            subtitle: Text('${g.qtd} un × ${reais(g.precoCentavos)}'),
            trailing: Text(reais(g.totalCentavos), style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        const Divider(),
        ListTile(
          title: const Text('Total em aberto', style: TextStyle(fontWeight: FontWeight.w700)),
          trailing: Text(reais(vm.totalCentavos),
              style: const TextStyle(fontWeight: FontWeight.w700, color: corMarca, fontSize: 16)),
        ),
      ]),
    );
  }
}

class _AbaCompras extends StatelessWidget {
  final bool modoAdmin;
  const _AbaCompras({required this.modoAdmin});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<VendasListaViewModel>();
    return EstadoView(
      estado: vm.estado,
      mensagemErro: vm.mensagemErro,
      aoTentarDeNovo: vm.reiniciar,
      mensagemVazio: 'Nenhuma compra ainda.',
      conteudo: (_) => ListView.separated(
        itemCount: vm.itens.length + 1,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, i) {
          if (i == vm.itens.length) {
            return BotaoCarregarMais(visivel: vm.temMais, carregando: vm.carregandoMais, aoTocar: vm.carregarMais);
          }
          final v = vm.itens[i];
          return VendaTile(
            venda: v,
            mostrarNome: false,
            aoTocar: () => mostrarDetalhesVenda(
              context,
              v,
              aoEditar: modoAdmin
                  ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => NovaVendaView(editar: v)))
                  : null,
              aoExcluir: modoAdmin ? () => vm.excluir(v) : null,
            ),
          );
        },
      ),
    );
  }
}

class _AbaPagamentos extends StatelessWidget {
  final bool modoAdmin;
  const _AbaPagamentos({required this.modoAdmin});
  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PagamentosListaViewModel>();
    return EstadoView(
      estado: vm.estado,
      mensagemErro: vm.mensagemErro,
      aoTentarDeNovo: vm.reiniciar,
      mensagemVazio: 'Nenhum pagamento ainda.',
      conteudo: (_) => ListView.separated(
        itemCount: vm.itens.length + 1,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, i) {
          if (i == vm.itens.length) {
            return BotaoCarregarMais(visivel: vm.temMais, carregando: vm.carregandoMais, aoTocar: vm.carregarMais);
          }
          final p = vm.itens[i];
          return PagamentoTile(
            pagamento: p,
            mostrarNome: false,
            aoTocar: () => mostrarDetalhesPagamento(
              context,
              p,
              aoEditar: modoAdmin
                  ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => NovoPagamentoView(editar: p)))
                  : null,
              aoExcluir: modoAdmin ? () => vm.excluir(p) : null,
            ),
          );
        },
      ),
    );
  }
}
