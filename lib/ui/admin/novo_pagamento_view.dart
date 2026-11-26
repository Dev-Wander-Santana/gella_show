import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../dominio/modelos.dart';
import '../comum/formato.dart';
import '../comum/widgets.dart';
import '../tema.dart';
import 'nova_venda_view.dart';
import 'novo_pagamento_viewmodel.dart';

class NovoPagamentoView extends StatelessWidget {
  final Pagamento? editar;
  final String? funcionarioId;
  const NovoPagamentoView({super.key, this.editar, this.funcionarioId});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (c) =>
            NovoPagamentoViewModel(c.read(), c.read(), c.read(), editar: editar, funcionarioId: funcionarioId)
              ..iniciar(),
        child: const _NovoPagamento(),
      );
}

class _NovoPagamento extends StatefulWidget {
  const _NovoPagamento();
  @override
  State<_NovoPagamento> createState() => _NovoPagamentoState();
}

class _NovoPagamentoState extends State<_NovoPagamento> {
  late final _obs = TextEditingController(text: context.read<NovoPagamentoViewModel>().obs0);

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<NovoPagamentoViewModel>();
    return Scaffold(
      appBar: AppBar(title: Text(vm.editando ? 'Editar pagamento' : 'Registrar pagamento')),
      body: EstadoView(
        estado: vm.estado,
        mensagemErro: vm.mensagemErro,
        conteudo: (_) => _formulario(vm),
      ),
      bottomNavigationBar: BarraTotal(
        unidades: vm.unidades,
        valor: reais(vm.total),
        cor: corSucesso,
        ocupado: vm.ocupado,
        aoSalvar: vm.podeSalvar
            ? () async {
                final r = await vm.salvar(_obs.text);
                if (context.mounted && mostrarResultado(context, r)) Navigator.pop(context);
              }
            : null,
      ),
    );
  }

  Widget _formulario(NovoPagamentoViewModel vm) {
    final grupos = vm.grupos;
    return LimiteLargura(
      largura: 760,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        if (vm.editando)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person),
            title: const Text('Funcionário'),
            subtitle: Text(vm.editar!.funcionarioNome),
          )
        else
          DropdownButtonFormField<String>(
            initialValue: vm.opcoes.any((f) => f.id == vm.funcionarioId) ? vm.funcionarioId : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Funcionário', prefixIcon: Icon(Icons.person)),
            items: [
              for (final f in vm.opcoes)
                DropdownMenuItem(
                  value: f.id,
                  child: Text('${f.nome} — deve ${reais(f.saldoCentavos)}', overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: vm.escolherFuncionario,
          ),
        CampoData(data: vm.data, aoMudar: vm.mudarData),
        const Divider(),
        if (vm.funcionarioId == null)
          const Mensagem('Escolha o funcionário para ver o que ele deve.')
        else if (vm.carregandoGrupos)
          const Padding(padding: EdgeInsets.all(24), child: Carregando())
        else if (vm.erro != null)
          Mensagem(vm.mensagemErro,
              icone: Icons.cloud_off,
              acao: OutlinedButton(onPressed: vm.carregarPendencias, child: const Text('Tentar de novo')))
        else if (grupos == null || grupos.isEmpty)
          const Mensagem('Este funcionário não deve nada.', icone: Icons.check_circle_outline)
        else ...[
          Row(children: [
            const Expanded(
              child: Text('Quantas unidades ele está pagando?',
                  style: TextStyle(fontWeight: FontWeight.w700, color: corMarca)),
            ),
            TextButton(onPressed: vm.pagarTudo, child: const Text('Pagar tudo')),
            TextButton(onPressed: vm.limpar, child: const Text('Limpar')),
          ]),
          for (final g in grupos)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(g.nome),
              subtitle: Text('${reais(g.precoCentavos)} · deve ${g.qtd} un'),
              trailing: SeletorQuantidade(
                rotulo: g.nome,
                valor: vm.qtd(g),
                maximo: g.qtd,
                aoMudar: (n) => vm.mudarQtd(g, n),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _obs,
            maxLength: 200,
            decoration: const InputDecoration(labelText: 'Observação (opcional)', hintText: 'Ex.: pagou em dinheiro'),
          ),
        ],
      ]),
    );
  }
}
