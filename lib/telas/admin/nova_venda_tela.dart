import 'package:flutter/material.dart';

import '../../modelos.dart';
import '../../servicos/repositorio.dart';
import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comum.dart';

/// Lança (ou edita) uma venda fiado para um funcionário.
class NovaVendaTela extends StatefulWidget {
  final Venda? editar;
  final String? funcionarioId;
  const NovaVendaTela({super.key, this.editar, this.funcionarioId});

  @override
  State<NovaVendaTela> createState() => _NovaVendaTelaState();
}

class _NovaVendaTelaState extends State<NovaVendaTela> {
  late final Stream<List<Funcionario>> _funcs = repo.funcionarios();
  late final Stream<List<Produto>> _prods = repo.produtos();

  String? _funcId;
  DateTime _data = DateTime.now();
  final Map<String, int> _qtds = {};
  final Map<String, int> _antigos = {}; // quantidades da venda original (edição)
  final Map<String, int> _precoAntigo = {};
  bool _salvando = false;

  bool get _editando => widget.editar != null;

  @override
  void initState() {
    super.initState();
    final v = widget.editar;
    if (v != null) {
      _funcId = v.funcionarioId;
      _data = v.data;
      for (final i in v.itens) {
        _qtds[i.produtoId] = (_qtds[i.produtoId] ?? 0) + i.qtd;
        _antigos[i.produtoId] = (_antigos[i.produtoId] ?? 0) + i.qtd;
        _precoAntigo[i.produtoId] = i.precoCentavos;
      }
    } else {
      _funcId = widget.funcionarioId;
    }
  }

  int _preco(Produto p) => _precoAntigo[p.id] ?? p.precoCentavos;
  int _disponivel(Produto p) => p.estoque + (_antigos[p.id] ?? 0);

  Future<void> _salvar(List<Funcionario> funcs) async {
    final id = _funcId;
    if (id == null) {
      mostrarAviso(context, 'Escolha o funcionário.');
      return;
    }
    setState(() => _salvando = true);
    final ok = await executar(context, () {
      if (_editando) return repo.editarVenda(widget.editar!, _qtds, _data);
      final f = funcs.firstWhere((f) => f.id == id);
      return repo.registrarVenda(
        funcionarioId: f.id,
        funcionarioNome: f.nome,
        qtdPorProduto: _qtds,
        data: _data,
      );
    }, sucesso: _editando ? 'Venda atualizada' : 'Venda lançada');
    if (!mounted) return;
    setState(() => _salvando = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Funcionario>>(
      stream: _funcs,
      builder: (context, sf) => StreamBuilder<List<Produto>>(
        stream: _prods,
        builder: (context, sp) {
          final erro = sf.error ?? sp.error;
          final funcs = sf.data;
          final prods = sp.data;
          Widget corpo;
          var total = 0;
          var unidades = 0;
          if (erro != null) {
            corpo = Mensagem(mensagemDe(erro));
          } else if (funcs == null || prods == null) {
            corpo = const Carregando();
          } else {
            for (final p in prods) {
              final q = _qtds[p.id] ?? 0;
              total += q * _preco(p);
              unidades += q;
            }
            corpo = _formulario(funcs, prods);
          }
          return Scaffold(
            appBar: AppBar(title: Text(_editando ? 'Editar venda' : 'Nova venda')),
            body: corpo,
            bottomNavigationBar: SafeArea(
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Colors.black12)),
                ),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('$unidades unidades',
                            style: const TextStyle(color: Colors.black54)),
                        Text(reais(total),
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.w700, color: corMarca)),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(140, 50)),
                    onPressed: _salvando || funcs == null || unidades == 0
                        ? null
                        : () => _salvar(funcs),
                    icon: _salvando
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.check),
                    label: const Text('Salvar'),
                  ),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _formulario(List<Funcionario> funcs, List<Produto> prods) {
    final opcoes = funcs.where((f) => f.ativo || f.id == _funcId).toList();
    final visiveis = prods.where((p) => p.ativo || (_qtds[p.id] ?? 0) > 0).toList();
    final categorias = <String, List<Produto>>{};
    for (final p in visiveis) {
      categorias.putIfAbsent(p.categoria, () => []).add(p);
    }

    return LimiteLargura(
      largura: 760,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_editando)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person),
              title: const Text('Funcionário'),
              subtitle: Text(widget.editar!.funcionarioNome),
            )
          else
            DropdownButtonFormField<String>(
              value: opcoes.any((f) => f.id == _funcId) ? _funcId : null,
              isExpanded: true,
              decoration: const InputDecoration(
                  labelText: 'Funcionário', prefixIcon: Icon(Icons.person)),
              items: [
                for (final f in opcoes)
                  DropdownMenuItem(value: f.id, child: Text(f.nome)),
              ],
              onChanged: (v) => setState(() => _funcId = v),
            ),
          if (opcoes.isEmpty && !_editando)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Cadastre um funcionário na aba Funcionários.'),
            ),
          CampoData(data: _data, aoMudar: (d) => setState(() => _data = d)),
          const Divider(),
          for (final cat in categorias.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Text(cat.key,
                  style: const TextStyle(fontWeight: FontWeight.w700, color: corMarca)),
            ),
            for (final p in cat.value)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p.nome),
                subtitle: Text('${reais(_preco(p))} · estoque: ${_disponivel(p)}',
                    style: TextStyle(
                        color: _disponivel(p) <= 0 ? Colors.red.shade800 : null)),
                trailing: SeletorQuantidade(
                  valor: _qtds[p.id] ?? 0,
                  maximo: _disponivel(p),
                  aoMudar: (n) => setState(() => _qtds[p.id] = n),
                ),
              ),
          ],
          if (visiveis.isEmpty)
            const Mensagem('Nenhum produto ativo. Cadastre na aba Produtos.'),
        ],
      ),
    );
  }
}
