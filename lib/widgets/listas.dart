import 'package:flutter/material.dart';

import '../modelos.dart';
import '../servicos/repositorio.dart';
import '../tema.dart';
import '../telas/admin/novo_pagamento_tela.dart';
import '../telas/admin/nova_venda_tela.dart';
import '../util/formato.dart';
import 'comum.dart';

class VendaTile extends StatelessWidget {
  final Venda venda;
  final bool mostrarNome;
  final VoidCallback? aoTocar;
  const VendaTile({super.key, required this.venda, this.mostrarNome = true, this.aoTocar});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: aoTocar,
      leading: const CircleAvatar(
        backgroundColor: Color(0xFFFBE9E7),
        child: Icon(Icons.icecream, color: corMarca),
      ),
      title: Text(mostrarNome ? venda.funcionarioNome : 'Compra de ${dataHora(venda.data)}',
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        mostrarNome ? '${dataHora(venda.data)}\n${venda.resumo}' : venda.resumo,
        maxLines: mostrarNome ? 2 : 2,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: mostrarNome,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(reais(venda.totalCentavos),
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          ChipStatus(venda.status),
        ],
      ),
    );
  }
}

class PagamentoTile extends StatelessWidget {
  final Pagamento pagamento;
  final bool mostrarNome;
  final VoidCallback? aoTocar;
  const PagamentoTile(
      {super.key, required this.pagamento, this.mostrarNome = true, this.aoTocar});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: aoTocar,
      leading: CircleAvatar(
        backgroundColor: Colors.green.shade50,
        child: Icon(Icons.payments_outlined, color: Colors.green.shade800),
      ),
      title: Text(
          mostrarNome ? pagamento.funcionarioNome : 'Pagamento de ${dataHora(pagamento.data)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis),
      subtitle: Text(
        mostrarNome ? '${dataHora(pagamento.data)}\n${pagamento.resumo}' : pagamento.resumo,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: mostrarNome,
      trailing: Text(reais(pagamento.totalCentavos),
          style: TextStyle(fontWeight: FontWeight.w700, color: Colors.green.shade800)),
    );
  }
}

Widget _linhaTotal(String rotulo, String valor, {bool forte = false, Color? cor}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        Expanded(child: Text(rotulo)),
        Text(valor,
            style: TextStyle(
                fontWeight: forte ? FontWeight.w700 : FontWeight.normal, color: cor)),
      ]),
    );

void mostrarDetalhesVenda(BuildContext context, Venda v, {bool admin = false}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Compra de ${dataHora(v.data)}',
                style: Theme.of(ctx).textTheme.titleLarge),
            if (admin) Text(v.funcionarioNome, style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 8),
            for (final i in v.itens)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${i.qtd}× ${i.nome}'),
                subtitle: Text('${reais(i.precoCentavos)} cada · pago ${i.qtdPaga} de ${i.qtd}'),
                trailing: Text(reais(i.subtotal)),
              ),
            const Divider(),
            _linhaTotal('Total', reais(v.totalCentavos), forte: true),
            _linhaTotal('Pago', reais(v.pagoCentavos), cor: Colors.green.shade800),
            _linhaTotal('Falta', reais(v.faltaCentavos), forte: true, cor: corMarca),
            if (admin) ...[
              const SizedBox(height: 16),
              if (v.pagoCentavos > 0)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Esta venda tem pagamento ligado a ela. Para editar ou excluir, '
                    'exclua antes o pagamento.',
                    style: TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                ),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.edit),
                    label: const Text('Editar'),
                    onPressed: v.pagoCentavos > 0
                        ? null
                        : () {
                            Navigator.pop(ctx);
                            Navigator.push(context,
                                MaterialPageRoute(builder: (_) => NovaVendaTela(editar: v)));
                          },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade800),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Excluir'),
                    onPressed: v.pagoCentavos > 0
                        ? null
                        : () async {
                            final ok = await confirmar(ctx,
                                titulo: 'Excluir venda?',
                                mensagem:
                                    'Os picolés voltam para o estoque e o valor sai da conta de ${v.funcionarioNome}.',
                                botao: 'Excluir');
                            if (!ok || !ctx.mounted) return;
                            final feito = await executar(ctx, () => repo.excluirVenda(v),
                                sucesso: 'Venda excluída');
                            if (feito && ctx.mounted) Navigator.pop(ctx);
                          },
                  ),
                ),
              ]),
            ],
          ],
        ),
      ),
    ),
  );
}

void mostrarDetalhesPagamento(BuildContext context, Pagamento p, {bool admin = false}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Pagamento de ${dataHora(p.data)}',
                style: Theme.of(ctx).textTheme.titleLarge),
            if (admin) Text(p.funcionarioNome, style: const TextStyle(color: Colors.black54)),
            if (p.obs.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('Obs.: ${p.obs}'),
            ],
            const SizedBox(height: 8),
            for (final g in p.grupos)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${g.qtd}× ${g.nome}'),
                subtitle: Text('${reais(g.precoCentavos)} cada'),
                trailing: Text(reais(g.totalCentavos)),
              ),
            const Divider(),
            _linhaTotal('Total pago', reais(p.totalCentavos),
                forte: true, cor: Colors.green.shade800),
            if (admin) ...[
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.edit),
                    label: const Text('Editar'),
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.push(context,
                          MaterialPageRoute(builder: (_) => NovoPagamentoTela(editar: p)));
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade800),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Excluir'),
                    onPressed: () async {
                      final ok = await confirmar(ctx,
                          titulo: 'Excluir pagamento?',
                          mensagem:
                              'As ${p.unidades} unidades voltam a ficar como devidas por ${p.funcionarioNome}.',
                          botao: 'Excluir');
                      if (!ok || !ctx.mounted) return;
                      final feito = await executar(ctx, () => repo.excluirPagamento(p),
                          sucesso: 'Pagamento excluído');
                      if (feito && ctx.mounted) Navigator.pop(ctx);
                    },
                  ),
                ),
              ]),
            ],
          ],
        ),
      ),
    ),
  );
}
