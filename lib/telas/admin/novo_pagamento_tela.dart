import 'package:flutter/material.dart';

import '../../modelos.dart';
import '../../servicos/repositorio.dart';
import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comum.dart';

/// Registra (ou edita) um pagamento escolhendo quantas unidades de cada
/// produto o funcionário está pagando.
class NovoPagamentoTela extends StatefulWidget {
  final Pagamento? editar;
  final String? funcionarioId;
  const NovoPagamentoTela({super.key, this.editar, this.funcionarioId});

  @override
  State<NovoPagamentoTela> createState() => _NovoPagamentoTelaState();
}

class _NovoPagamentoTelaState extends State<NovoPagamentoTela> {
  late final Stream<List<Funcionario>> _funcs = repo.funcionarios();
  final _obs = TextEditingController();

  String? _funcId;
  DateTime _data = DateTime.now();
  final Map<String, int> _qtds = {};
  List<GrupoPendente>? _grupos;
  Object? _erroCarga;
  bool _salvando = false;

  bool get _editando => widget.editar != null;

  @override
  void initState() {
    super.initState();
    final p = widget.editar;
    if (p != null) {
      _funcId = p.funcionarioId;
      _data = p.data;
      _obs.text = p.obs;
      _qtds.addAll(p.qtdPorChave);
    } else {
      _funcId = widget.funcionarioId;
    }
    if (_funcId != null) _carregar();
  }

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final id = _funcId;
    if (id == null) return;
    // _grupos/_erroCarga já foram zerados por quem chamou.
    try {
      final g = await repo.gruposPendentes(id, somandoPagamento: widget.editar);
      if (mounted && id == _funcId) setState(() => _grupos = g);
    } catch (e) {
      if (mounted) setState(() => _erroCarga = e);
    }
  }

  int get _total {
    var t = 0;
    for (final g in _grupos ?? const <GrupoPendente>[]) {
      t += (_qtds[g.chave] ?? 0) * g.precoCentavos;
    }
    return t;
  }

  int get _unidades => _qtds.values.fold(0, (s, q) => s + q);

  Future<void> _salvar(List<Funcionario> funcs) async {
    final id = _funcId;
    if (id == null) return;
    setState(() => _salvando = true);
    final ok = await executar(context, () {
      if (_editando) {
        return repo.editarPagamento(widget.editar!, _qtds, _data, _obs.text);
      }
      final f = funcs.firstWhere((f) => f.id == id);
      return repo.registrarPagamento(
        funcionarioId: f.id,
        funcionarioNome: f.nome,
        qtdPorChave: _qtds,
        data: _data,
        obs: _obs.text,
      );
    }, sucesso: _editando ? 'Pagamento atualizado' : 'Pagamento registrado');
    if (!mounted) return;
    setState(() => _salvando = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Funcionario>>(
      stream: _funcs,
      builder: (context, sf) {
        final funcs = sf.data;
        return Scaffold(
          appBar: AppBar(title: Text(_editando ? 'Editar pagamento' : 'Registrar pagamento')),
          body: sf.hasError
              ? Mensagem(mensagemDe(sf.error!))
              : funcs == null
                  ? const Carregando()
                  : _formulario(funcs),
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
                      Text('$_unidades unidades',
                          style: const TextStyle(color: Colors.black54)),
                      Text(reais(_total),
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: Colors.green.shade800)),
                    ],
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(140, 50)),
                  onPressed: _salvando || funcs == null || _unidades == 0
                      ? null
                      : () => _salvar(funcs),
                  icon: _salvando
                      ? const SizedBox(
                          width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.check),
                  label: const Text('Salvar'),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }

  Widget _formulario(List<Funcionario> funcs) {
    final opcoes = funcs
        .where((f) => f.ativo || f.saldoCentavos > 0 || f.id == _funcId)
        .toList();
    final grupos = _grupos;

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
                  DropdownMenuItem(
                    value: f.id,
                    child: Text('${f.nome} — deve ${reais(f.saldoCentavos)}',
                        overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) {
                setState(() {
                  _funcId = v;
                  _qtds.clear();
                  _grupos = null;
                  _erroCarga = null;
                });
                _carregar();
              },
            ),
          CampoData(data: _data, aoMudar: (d) => setState(() => _data = d)),
          const Divider(),
          if (_funcId == null)
            const Mensagem('Escolha o funcionário para ver o que ele deve.')
          else if (_erroCarga != null)
            Mensagem(mensagemDe(_erroCarga!))
          else if (grupos == null)
            const Padding(padding: EdgeInsets.all(24), child: Carregando())
          else if (grupos.isEmpty)
            const Mensagem('Este funcionário não deve nada.',
                icone: Icons.check_circle_outline)
          else ...[
            Row(children: [
              const Expanded(
                child: Text('Quantas unidades ele está pagando?',
                    style: TextStyle(fontWeight: FontWeight.w700, color: corMarca)),
              ),
              TextButton(
                onPressed: () => setState(() {
                  for (final g in grupos) {
                    _qtds[g.chave] = g.qtd;
                  }
                }),
                child: const Text('Pagar tudo'),
              ),
              TextButton(
                onPressed: () => setState(_qtds.clear),
                child: const Text('Limpar'),
              ),
            ]),
            for (final g in grupos)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(g.nome),
                subtitle: Text('${reais(g.precoCentavos)} · deve ${g.qtd} un'),
                trailing: SeletorQuantidade(
                  valor: _qtds[g.chave] ?? 0,
                  maximo: g.qtd,
                  aoMudar: (n) => setState(() => _qtds[g.chave] = n),
                ),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _obs,
              decoration: const InputDecoration(
                labelText: 'Observação (opcional)',
                hintText: 'Ex.: pagou em dinheiro',
              ),
            ),
          ],
        ],
      ),
    );
  }
}
