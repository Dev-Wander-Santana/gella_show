import 'package:flutter/material.dart';

import '../../modelos.dart';
import '../../servicos/repositorio.dart';
import '../../util/formato.dart';
import '../../widgets/comum.dart';
import '../../widgets/listas.dart';
import 'nova_venda_tela.dart';

/// Filtro por funcionário usado nas listas de vendas e pagamentos.
class FiltroFuncionario extends StatefulWidget {
  final String? valor;
  final ValueChanged<String?> aoMudar;
  const FiltroFuncionario({super.key, required this.valor, required this.aoMudar});
  @override
  State<FiltroFuncionario> createState() => _FiltroFuncionarioState();
}

class _FiltroFuncionarioState extends State<FiltroFuncionario> {
  late final Stream<List<Funcionario>> _funcs = repo.funcionarios();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Funcionario>>(
        stream: _funcs,
        builder: (context, s) {
          final funcs = s.data ?? const <Funcionario>[];
          final existe = funcs.any((f) => f.id == widget.valor);
          return DropdownButtonFormField<String?>(
            value: existe ? widget.valor : null,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Funcionário',
              prefixIcon: Icon(Icons.filter_list),
              isDense: true,
            ),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Todos')),
              for (final f in funcs)
                DropdownMenuItem<String?>(value: f.id, child: Text(f.nome)),
            ],
            onChanged: widget.aoMudar,
          );
        },
      );
}

class VendasTela extends StatefulWidget {
  const VendasTela({super.key});
  @override
  State<VendasTela> createState() => _VendasTelaState();
}

class _VendasTelaState extends State<VendasTela> {
  late final Stream<List<Venda>> _vendas = repo.vendasRecentes();
  String? _filtro;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_vendas',
        icon: const Icon(Icons.add),
        label: const Text('Nova venda'),
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const NovaVendaTela())),
      ),
      body: LimiteLargura(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: FiltroFuncionario(
                valor: _filtro, aoMudar: (v) => setState(() => _filtro = v)),
          ),
          Expanded(
            child: StreamBuilder<List<Venda>>(
              stream: _vendas,
              builder: (context, s) {
                if (s.hasError) return Mensagem(mensagemDe(s.error!));
                if (!s.hasData) return const Carregando();
                final vendas = s.data!
                    .where((v) => _filtro == null || v.funcionarioId == _filtro)
                    .toList();
                if (vendas.isEmpty) {
                  return const Mensagem('Nenhuma venda lançada.',
                      icone: Icons.shopping_bag_outlined);
                }
                return ListView.separated(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: vendas.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) => VendaTile(
                    venda: vendas[i],
                    aoTocar: () => mostrarDetalhesVenda(context, vendas[i], admin: true),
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
