import 'package:flutter/material.dart';

import '../modelos.dart';
import '../servicos/repositorio.dart';
import '../tema.dart';
import '../util/formato.dart';
import 'comum.dart';
import 'listas.dart';

/// Resumo + abas Devendo / Compras / Pagamentos de um funcionário.
/// Usado na tela do próprio funcionário e no detalhe do admin.
class ExtratoFuncionario extends StatefulWidget {
  final String funcionarioId;
  final bool modoAdmin;
  const ExtratoFuncionario({super.key, required this.funcionarioId, this.modoAdmin = false});

  @override
  State<ExtratoFuncionario> createState() => _ExtratoFuncionarioState();
}

class _ExtratoFuncionarioState extends State<ExtratoFuncionario> {
  late final Stream<Funcionario?> _func = repo.funcionario(widget.funcionarioId);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Funcionario?>(
      stream: _func,
      builder: (context, sf) {
        if (sf.hasError) return Mensagem(mensagemDe(sf.error!), icone: Icons.cloud_off);
        if (sf.connectionState == ConnectionState.waiting) return const Carregando();
        final f = sf.data;
        if (f == null) return const Mensagem('Cadastro não encontrado.');
        if (!f.ativo && !widget.modoAdmin) {
          return const Mensagem('Seu acesso foi desativado. Fale com o administrador.',
              icone: Icons.block);
        }
        return DefaultTabController(
          length: 3,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!widget.modoAdmin)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text('Olá, ${f.nome.split(' ').first}!',
                            style: Theme.of(context).textTheme.headlineSmall),
                      ),
                    GradeCartoes(colunasLargo: 3, filhos: [
                      CartaoValor(
                        titulo: widget.modoAdmin ? 'Deve' : 'Você deve',
                        valor: reais(f.saldoCentavos),
                        detalhe: '${f.unidadesPendentes} unidades',
                        icone: Icons.account_balance_wallet_outlined,
                        destaque: true,
                      ),
                      CartaoValor(
                        titulo: widget.modoAdmin ? 'Já comprou (total)' : 'Já comprou',
                        valor: reais(f.compradoCentavos),
                        icone: Icons.icecream,
                      ),
                      CartaoValor(
                        titulo: 'Já pagou',
                        valor: reais(f.pagoCentavos),
                        icone: Icons.check_circle_outline,
                      ),
                    ]),
                  ],
                ),
              ),
              const TabBar(tabs: [
                Tab(text: 'Devendo'),
                Tab(text: 'Compras'),
                Tab(text: 'Pagamentos'),
              ]),
              Expanded(
                child: TabBarView(children: [
                  _AbaDevendo(widget.funcionarioId),
                  _AbaCompras(widget.funcionarioId, widget.modoAdmin),
                  _AbaPagamentos(widget.funcionarioId, widget.modoAdmin),
                ]),
              ),
            ],
          ),
        );
      },
    );
  }
}

// Cada aba cria o próprio stream: as abas são recriadas ao trocar de aba.

class _AbaDevendo extends StatefulWidget {
  final String funcionarioId;
  const _AbaDevendo(this.funcionarioId);
  @override
  State<_AbaDevendo> createState() => _AbaDevendoState();
}

class _AbaDevendoState extends State<_AbaDevendo> {
  late final Stream<List<Venda>> _vendas = repo.vendasDoFuncionario(widget.funcionarioId);

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Venda>>(
        stream: _vendas,
        builder: (context, s) {
          if (s.hasError) return Mensagem(mensagemDe(s.error!));
          if (!s.hasData) return const Carregando();
          final grupos = agruparPendencias(s.data!);
          if (grupos.isEmpty) {
            return const Mensagem('Tudo pago! Nenhuma pendência.',
                icone: Icons.check_circle_outline);
          }
          final total = grupos.fold<int>(0, (t, g) => t + g.totalCentavos);
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              for (final g in grupos)
                ListTile(
                  title: Text(g.nome),
                  subtitle: Text('${g.qtd} un × ${reais(g.precoCentavos)}'),
                  trailing: Text(reais(g.totalCentavos),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              const Divider(),
              ListTile(
                title: const Text('Total em aberto',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                trailing: Text(reais(total),
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, color: corMarca, fontSize: 16)),
              ),
            ],
          );
        },
      );
}

class _AbaCompras extends StatefulWidget {
  final String funcionarioId;
  final bool admin;
  const _AbaCompras(this.funcionarioId, this.admin);
  @override
  State<_AbaCompras> createState() => _AbaComprasState();
}

class _AbaComprasState extends State<_AbaCompras> {
  late final Stream<List<Venda>> _vendas = repo.vendasDoFuncionario(widget.funcionarioId);

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Venda>>(
        stream: _vendas,
        builder: (context, s) {
          if (s.hasError) return Mensagem(mensagemDe(s.error!));
          if (!s.hasData) return const Carregando();
          final vendas = s.data!;
          if (vendas.isEmpty) return const Mensagem('Nenhuma compra ainda.');
          return ListView.separated(
            itemCount: vendas.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) => VendaTile(
              venda: vendas[i],
              mostrarNome: false,
              aoTocar: () => mostrarDetalhesVenda(context, vendas[i], admin: widget.admin),
            ),
          );
        },
      );
}

class _AbaPagamentos extends StatefulWidget {
  final String funcionarioId;
  final bool admin;
  const _AbaPagamentos(this.funcionarioId, this.admin);
  @override
  State<_AbaPagamentos> createState() => _AbaPagamentosState();
}

class _AbaPagamentosState extends State<_AbaPagamentos> {
  late final Stream<List<Pagamento>> _pags =
      repo.pagamentosDoFuncionario(widget.funcionarioId);

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Pagamento>>(
        stream: _pags,
        builder: (context, s) {
          if (s.hasError) return Mensagem(mensagemDe(s.error!));
          if (!s.hasData) return const Carregando();
          final pags = s.data!;
          if (pags.isEmpty) return const Mensagem('Nenhum pagamento ainda.');
          return ListView.separated(
            itemCount: pags.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) => PagamentoTile(
              pagamento: pags[i],
              mostrarNome: false,
              aoTocar: () => mostrarDetalhesPagamento(context, pags[i], admin: widget.admin),
            ),
          );
        },
      );
}
