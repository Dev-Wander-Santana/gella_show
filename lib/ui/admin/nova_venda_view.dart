import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../dominio/modelos.dart';
import '../comum/formato.dart';
import '../comum/widgets.dart';
import '../tema.dart';
import 'nova_venda_viewmodel.dart';

class NovaVendaView extends StatelessWidget {
  final Venda? editar;
  final String? funcionarioId;
  const NovaVendaView({super.key, this.editar, this.funcionarioId});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (c) => NovaVendaViewModel(c.read(), c.read(), c.read(), c.read(),
            editar: editar, funcionarioId: funcionarioId)
          ..iniciar(),
        child: const _NovaVenda(),
      );
}

class _NovaVenda extends StatelessWidget {
  const _NovaVenda();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<NovaVendaViewModel>();
    return Scaffold(
      appBar: AppBar(title: Text(vm.editando ? 'Editar venda' : 'Nova venda')),
      body: EstadoView(
        estado: vm.estado,
        mensagemErro: vm.mensagemErro,
        conteudo: (_) => _Formulario(vm),
      ),
      bottomNavigationBar: BarraTotal(
        unidades: vm.unidades,
        valor: reais(vm.total),
        cor: corMarca,
        ocupado: vm.ocupado,
        aoSalvar: vm.podeSalvar
            ? () async {
                final r = await vm.salvar();
                if (context.mounted && mostrarResultado(context, r)) Navigator.pop(context);
              }
            : null,
      ),
    );
  }
}

class _Formulario extends StatelessWidget {
  final NovaVendaViewModel vm;
  const _Formulario(this.vm);

  @override
  Widget build(BuildContext context) {
    final categorias = vm.porCategoria;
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
        else ...[
          DropdownButtonFormField<String>(
            initialValue: vm.opcoes.any((f) => f.id == vm.funcionarioId) ? vm.funcionarioId : null,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Funcionário', prefixIcon: Icon(Icons.person)),
            validator: (v) => v == null ? 'Escolha o funcionário' : null,
            autovalidateMode: AutovalidateMode.always,
            items: [for (final f in vm.opcoes) DropdownMenuItem(value: f.id, child: Text(f.nome))],
            onChanged: vm.escolherFuncionario,
          ),
          if (vm.opcoes.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Cadastre um funcionário na aba Funcionários.'),
            ),
        ],
        CampoData(data: vm.data, aoMudar: vm.mudarData),
        const Divider(),
        for (final cat in categorias.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Semantics(
              header: true,
              child: Text(cat.key, style: const TextStyle(fontWeight: FontWeight.w700, color: corMarca)),
            ),
          ),
          for (final p in cat.value)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(p.nome),
              subtitle: Text('${reais(vm.preco(p))} · estoque: ${vm.disponivel(p)}',
                  style: TextStyle(color: vm.disponivel(p) <= 0 ? Colors.red.shade800 : null)),
              trailing: SeletorQuantidade(
                rotulo: p.nome,
                valor: vm.qtd(p),
                maximo: vm.disponivel(p),
                aoMudar: (n) => vm.mudarQtd(p, n),
              ),
            ),
        ],
        if (categorias.isEmpty) const Mensagem('Nenhum produto ativo. Cadastre na aba Produtos.'),
      ]),
    );
  }
}

/// Barra inferior com total e botão Salvar (venda e pagamento).
class BarraTotal extends StatelessWidget {
  final int unidades;
  final String valor;
  final Color cor;
  final bool ocupado;
  final VoidCallback? aoSalvar;
  const BarraTotal(
      {super.key,
      required this.unidades, required this.valor, required this.cor, required this.ocupado, this.aoSalvar});

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Container(
          decoration: const BoxDecoration(
              color: Colors.white, border: Border(top: BorderSide(color: Colors.black12))),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(children: [
            Expanded(
              child: MergeSemantics(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$unidades unidades', style: const TextStyle(color: Colors.black54)),
                  Text(valor, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: cor)),
                ]),
              ),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(140, 50)),
              onPressed: ocupado ? null : aoSalvar,
              icon: ocupado
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.check),
              label: const Text('Salvar'),
            ),
          ]),
        ),
      );
}
