import '../erros.dart';
import '../modelos.dart';

/// Resultado do cálculo de uma venda nova ou editada.
class CalculoVenda {
  final List<ItemVenda> itens;

  /// Quanto cada produto sai do estoque (negativo = volta ao estoque).
  final Map<String, int> saidaEstoque;

  const CalculoVenda(this.itens, this.saidaEstoque);

  int get totalCentavos => itens.fold(0, (s, i) => s + i.subtotal);
  int get unidades => itens.fold(0, (s, i) => s + i.qtd);
}

class MontagemVenda {
  static Map<String, int> _positivos(Map<String, int> m) =>
      Map.fromEntries(m.entries.where((e) => e.value > 0));

  /// Venda nova: usa o preço atual e exige estoque suficiente.
  static CalculoVenda nova(Map<String, int> pedido, Map<String, Produto> produtos) {
    final q = _positivos(pedido);
    if (q.isEmpty) throw const ErroNegocio('Escolha pelo menos um produto.');
    final itens = <ItemVenda>[];
    for (final e in q.entries) {
      final p = produtos[e.key];
      if (p == null) throw const ErroNegocio('Produto não encontrado.');
      if (!p.ativo) throw ErroNegocio('${p.nome} está desativado.');
      if (p.estoque < e.value) {
        throw ErroNegocio('Estoque insuficiente de ${p.nome}: tem ${p.estoque}. '
            'Lance a entrada no estoque antes.');
      }
      itens.add(ItemVenda(
          produtoId: p.id, nome: p.nome, precoCentavos: p.precoCentavos, qtd: e.value));
    }
    return CalculoVenda(itens, q);
  }

  /// Edição: mantém o preço do dia da venda original para os itens que já
  /// existiam e considera devolvidas ao estoque as quantidades antigas.
  static CalculoVenda edicao(Venda atual, Map<String, int> pedido, Map<String, Produto> produtos) {
    final novos = _positivos(pedido);
    if (novos.isEmpty) throw const ErroNegocio('Para tirar todos os itens, exclua a venda.');

    final antigos = <String, int>{};
    final itemAntigo = <String, ItemVenda>{};
    for (final i in atual.itens) {
      antigos[i.produtoId] = (antigos[i.produtoId] ?? 0) + i.qtd;
      itemAntigo[i.produtoId] = i;
    }

    final itens = <ItemVenda>[];
    for (final e in novos.entries) {
      final p = produtos[e.key];
      final antigo = itemAntigo[e.key];
      if (p == null && antigo == null) throw const ErroNegocio('Produto não encontrado.');
      final disponivel = (p?.estoque ?? 0) + (antigos[e.key] ?? 0);
      final nome = antigo?.nome ?? p!.nome;
      if (e.value > disponivel) throw ErroNegocio('Estoque insuficiente de $nome: tem $disponivel.');
      itens.add(ItemVenda(
        produtoId: e.key,
        nome: nome,
        precoCentavos: antigo?.precoCentavos ?? p!.precoCentavos,
        qtd: e.value,
      ));
    }

    final saida = <String, int>{};
    for (final id in {...antigos.keys, ...novos.keys}) {
      final diff = (novos[id] ?? 0) - (antigos[id] ?? 0);
      if (diff != 0) saida[id] = diff;
    }
    return CalculoVenda(itens, saida);
  }
}
