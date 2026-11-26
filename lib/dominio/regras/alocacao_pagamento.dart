import 'dart:math';

import '../erros.dart';
import '../modelos.dart';
import 'ciclo_venda.dart';

class ResultadoAlocacao {
  final List<ItemPagamento> itensPagamento;

  /// Novos itens de cada venda alterada (vendaId -> itens).
  final Map<String, List<ItemVenda>> vendasAlteradas;

  const ResultadoAlocacao(this.itensPagamento, this.vendasAlteradas);

  int get totalCentavos => itensPagamento.fold(0, (s, i) => s + i.subtotal);
  int get unidades => itensPagamento.fold(0, (s, i) => s + i.qtd);
}

/// Regra de pagamento por unidade: o funcionário escolhe quantas unidades de
/// cada produto/preço está pagando e a baixa acontece nas vendas MAIS ANTIGAS
/// primeiro (FIFO).
class AlocacaoPagamento {
  static ResultadoAlocacao alocar(List<Venda> vendasEmAberto, Map<String, int> pedido) {
    final restante = Map<String, int>.fromEntries(pedido.entries.where((e) => e.value > 0));
    if (restante.isEmpty) throw const ErroNegocio('Escolha pelo menos uma unidade para pagar.');

    final ordenadas = [...vendasEmAberto]..sort((a, b) => a.data.compareTo(b.data));
    final itensPag = <ItemPagamento>[];
    final alteradas = <String, List<ItemVenda>>{};

    for (final v in ordenadas) {
      List<ItemVenda>? itens;
      for (var idx = 0; idx < v.itens.length; idx++) {
        final it = v.itens[idx];
        final k = GrupoPendente.chaveDe(it.produtoId, it.precoCentavos);
        final falta = restante[k] ?? 0;
        if (falta <= 0 || it.pendente <= 0) continue;
        final q = min(falta, it.pendente);
        itens ??= List<ItemVenda>.from(v.itens);
        itens[idx] = it.comQtdPaga(it.qtdPaga + q);
        restante[k] = falta - q;
        itensPag.add(ItemPagamento(
          vendaId: v.id,
          indice: idx,
          produtoId: it.produtoId,
          nome: it.nome,
          precoCentavos: it.precoCentavos,
          qtd: q,
        ));
      }
      if (itens != null) {
        CicloVenda.validarTransicao(v.status, CicloVenda.statusDe(itens), porEstorno: false);
        alteradas[v.id] = itens;
      }
    }
    if (restante.values.any((q) => q > 0)) {
      throw const ErroNegocio(
          'A quantidade escolhida é maior do que o funcionário deve. Confira e tente de novo.');
    }
    return ResultadoAlocacao(itensPag, alteradas);
  }

  /// Desfaz um pagamento: as unidades voltam a ficar pendentes.
  static Map<String, List<ItemVenda>> estornar(
      Map<String, Venda> vendas, List<ItemPagamento> itensPagamento) {
    final novos = {for (final v in vendas.values) v.id: List<ItemVenda>.from(v.itens)};
    for (final it in itensPagamento) {
      final lista = novos[it.vendaId];
      if (lista == null || it.indice >= lista.length) continue;
      final iv = lista[it.indice];
      if (iv.produtoId != it.produtoId) continue;
      lista[it.indice] = iv.comQtdPaga(max(0, iv.qtdPaga - it.qtd));
    }
    for (final e in novos.entries) {
      CicloVenda.validarTransicao(vendas[e.key]!.status, CicloVenda.statusDe(e.value),
          porEstorno: true);
    }
    return novos;
  }
}
