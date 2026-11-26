import 'package:flutter/material.dart';

import '../../modelos.dart';
import '../../servicos/repositorio.dart';
import '../../util/formato.dart';
import '../../widgets/comum.dart';
import '../../widgets/listas.dart';
import 'novo_pagamento_tela.dart';
import 'vendas_tela.dart';

class PagamentosTela extends StatefulWidget {
  const PagamentosTela({super.key});
  @override
  State<PagamentosTela> createState() => _PagamentosTelaState();
}

class _PagamentosTelaState extends State<PagamentosTela> {
  late final Stream<List<Pagamento>> _pags = repo.pagamentosRecentes();
  String? _filtro;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_pagamentos',
        icon: const Icon(Icons.add),
        label: const Text('Registrar pagamento'),
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const NovoPagamentoTela())),
      ),
      body: LimiteLargura(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: FiltroFuncionario(
                valor: _filtro, aoMudar: (v) => setState(() => _filtro = v)),
          ),
          Expanded(
            child: StreamBuilder<List<Pagamento>>(
              stream: _pags,
              builder: (context, s) {
                if (s.hasError) return Mensagem(mensagemDe(s.error!));
                if (!s.hasData) return const Carregando();
                final pags = s.data!
                    .where((p) => _filtro == null || p.funcionarioId == _filtro)
                    .toList();
                if (pags.isEmpty) {
                  return const Mensagem('Nenhum pagamento registrado.',
                      icone: Icons.payments_outlined);
                }
                return ListView.separated(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: pags.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) => PagamentoTile(
                    pagamento: pags[i],
                    aoTocar: () => mostrarDetalhesPagamento(context, pags[i], admin: true),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}
