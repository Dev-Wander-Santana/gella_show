import '../modelos.dart';

const limiteEstoqueBaixo = 10;

class ItemRanking {
  final String rotulo;
  final int valor;
  final bool alerta;
  const ItemRanking(this.rotulo, this.valor, {this.alerta = false});
}

/// Números do painel do administrador, calculados sem nenhuma dependência
/// de interface (testável com dados de exemplo).
class Indicadores {
  final List<DateTime> dias;
  final List<int> vendidoPorDia;
  final List<int> recebidoPorDia;
  final int totalVendido;
  final int unidadesVendidas;
  final int totalRecebido;
  final int qtdPagamentos;
  final int aReceber;
  final int devedores;
  final int estoqueTotal;
  final int produtosBaixos;
  final List<ItemRanking> maisVendidos;
  final List<ItemRanking> estoquePorProduto;
  final List<ItemRanking> maioresDevedores;

  const Indicadores({
    required this.dias,
    required this.vendidoPorDia,
    required this.recebidoPorDia,
    required this.totalVendido,
    required this.unidadesVendidas,
    required this.totalRecebido,
    required this.qtdPagamentos,
    required this.aReceber,
    required this.devedores,
    required this.estoqueTotal,
    required this.produtosBaixos,
    required this.maisVendidos,
    required this.estoquePorProduto,
    required this.maioresDevedores,
  });

  /// Início do período: [dias] dias até hoje, ou o mês atual se dias == 0.
  static DateTime inicioDoPeriodo(int dias, DateTime agora) {
    final hoje = DateTime(agora.year, agora.month, agora.day);
    return dias == 0 ? DateTime(agora.year, agora.month, 1) : hoje.subtract(Duration(days: dias - 1));
  }

  static Indicadores calcular({
    required DateTime inicio,
    required DateTime agora,
    required List<Venda> vendas,
    required List<Pagamento> pagamentos,
    required List<Funcionario> funcionarios,
    required List<Produto> produtos,
  }) {
    final fim = DateTime(agora.year, agora.month, agora.day);
    final dias = <DateTime>[];
    for (var d = inicio; !d.isAfter(fim); d = DateTime(d.year, d.month, d.day + 1)) {
      dias.add(d);
    }
    int idx(DateTime t) => DateTime(t.year, t.month, t.day).difference(inicio).inDays;

    final vendido = List<int>.filled(dias.length, 0);
    final recebido = List<int>.filled(dias.length, 0);
    final porProduto = <String, int>{};
    var totalVendido = 0, unidades = 0, totalRecebido = 0;

    for (final v in vendas) {
      final i = idx(v.data);
      if (i >= 0 && i < dias.length) vendido[i] += v.totalCentavos;
      totalVendido += v.totalCentavos;
      unidades += v.unidades;
      for (final it in v.itens) {
        porProduto[it.nome] = (porProduto[it.nome] ?? 0) + it.qtd;
      }
    }
    for (final p in pagamentos) {
      final i = idx(p.data);
      if (i >= 0 && i < dias.length) recebido[i] += p.totalCentavos;
      totalRecebido += p.totalCentavos;
    }

    final ativos = produtos.where((p) => p.ativo).toList();
    final ranking = porProduto.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final devedores = funcionarios.where((f) => f.saldoCentavos > 0).toList()
      ..sort((a, b) => b.saldoCentavos.compareTo(a.saldoCentavos));

    return Indicadores(
      dias: dias,
      vendidoPorDia: vendido,
      recebidoPorDia: recebido,
      totalVendido: totalVendido,
      unidadesVendidas: unidades,
      totalRecebido: totalRecebido,
      qtdPagamentos: pagamentos.length,
      aReceber: funcionarios.fold(0, (t, f) => t + f.saldoCentavos),
      devedores: devedores.length,
      estoqueTotal: ativos.fold(0, (t, p) => t + p.estoque),
      produtosBaixos: ativos.where((p) => p.estoque <= limiteEstoqueBaixo).length,
      maisVendidos: [for (final e in ranking.take(10)) ItemRanking(e.key, e.value)],
      estoquePorProduto: [
        for (final p in ativos)
          ItemRanking(p.nome, p.estoque, alerta: p.estoque <= limiteEstoqueBaixo)
      ],
      maioresDevedores: [
        for (final f in devedores.take(10)) ItemRanking(f.nome, f.saldoCentavos)
      ],
    );
  }
}
