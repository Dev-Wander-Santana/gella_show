import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../dominio/regras/indicadores.dart';
import '../comum/formato.dart';
import '../comum/widgets.dart';
import '../tema.dart';
import 'painel_viewmodel.dart';

class PainelView extends StatelessWidget {
  const PainelView({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (c) => PainelViewModel(c.read(), c.read(), c.read(), c.read(), c.read())..iniciar(),
        child: const _Painel(),
      );
}

class _Painel extends StatelessWidget {
  const _Painel();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PainelViewModel>();
    return Column(children: [
      BannerConexao(doCache: vm.doCache, pendente: false),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(header: true, child: Text('Painel', style: Theme.of(context).textTheme.headlineSmall)),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 7, label: Text('7 dias')),
                ButtonSegment(value: 15, label: Text('15 dias')),
                ButtonSegment(value: 30, label: Text('30 dias')),
                ButtonSegment(value: 0, label: Text('Este mês')),
              ],
              selected: {vm.periodo},
              onSelectionChanged: (s) => vm.mudarPeriodo(s.first),
            ),
          ],
        ),
      ),
      Expanded(
        child: EstadoView(
          estado: vm.estado,
          mensagemErro: vm.mensagemErro,
          conteudo: (_) => _Conteudo(vm.indicadores!),
        ),
      ),
    ]);
  }
}

class _Conteudo extends StatelessWidget {
  final Indicadores i;
  const _Conteudo(this.i);

  @override
  Widget build(BuildContext context) {
    final rotulos = i.dias.map(diaMes).toList();
    return LimiteLargura(
      largura: 1200,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        GradeCartoes(filhos: [
          CartaoValor(
            titulo: 'Vendido no período',
            valor: reais(i.totalVendido),
            detalhe: '${i.unidadesVendidas} unidades',
            icone: Icons.shopping_bag_outlined,
          ),
          CartaoValor(
            titulo: 'Recebido no período',
            valor: reais(i.totalRecebido),
            detalhe: '${i.qtdPagamentos} pagamentos',
            icone: Icons.payments_outlined,
          ),
          CartaoValor(
            titulo: 'Total a receber',
            valor: reais(i.aReceber),
            detalhe: '${i.devedores} funcionários devendo',
            icone: Icons.account_balance_wallet_outlined,
            destaque: true,
          ),
          CartaoValor(
            titulo: 'Estoque atual',
            valor: '${i.estoqueTotal} un',
            detalhe: i.produtosBaixos > 0 ? '${i.produtosBaixos} produtos com estoque baixo' : 'Nenhum produto baixo',
            icone: Icons.inventory_2_outlined,
          ),
        ]),
        const SizedBox(height: 16),
        _Bloco(
          titulo: 'Vendas por dia (R\$)',
          child: _GraficoDias(valores: i.vendidoPorDia, rotulos: rotulos, cor: corMarca),
        ),
        _Bloco(
          titulo: 'Recebido por dia (R\$)',
          child: _GraficoDias(valores: i.recebidoPorDia, rotulos: rotulos, cor: corSucesso),
        ),
        LayoutBuilder(builder: (context, c) {
          final blocos = [
            _Bloco(
              titulo: 'Mais vendidos no período (unidades)',
              child: _BarrasHorizontais(itens: i.maisVendidos, formatar: (v) => '$v un'),
            ),
            _Bloco(
              titulo: 'Estoque por produto',
              child: _BarrasHorizontais(itens: i.estoquePorProduto, formatar: (v) => '$v un'),
            ),
            _Bloco(
              titulo: 'Quem mais deve',
              child: _BarrasHorizontais(itens: i.maioresDevedores, formatar: reais),
            ),
          ];
          if (c.maxWidth < 900) return Column(children: blocos);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var k = 0; k < blocos.length; k++) ...[
              if (k > 0) const SizedBox(width: 12),
              Expanded(child: blocos[k]),
            ],
          ]);
        }),
      ]),
    );
  }
}

class _Bloco extends StatelessWidget {
  final String titulo;
  final Widget child;
  const _Bloco({required this.titulo, required this.child});

  @override
  Widget build(BuildContext context) => Card(
        elevation: 0,
        color: Colors.white,
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.black12)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700))),
            const SizedBox(height: 16),
            child,
          ]),
        ),
      );
}

String _compacto(double centavos) {
  final r = centavos / 100;
  if (r >= 1000) return '${(r / 1000).toStringAsFixed(1).replaceAll('.', ',')} mil';
  return r.toStringAsFixed(0);
}

class _GraficoDias extends StatelessWidget {
  final List<int> valores; // centavos
  final List<String> rotulos;
  final Color cor;
  const _GraficoDias({required this.valores, required this.rotulos, required this.cor});

  @override
  Widget build(BuildContext context) {
    final maximo = valores.fold<int>(0, max);
    if (maximo == 0) {
      return const SizedBox(height: 120, child: Mensagem('Sem movimento no período.', icone: Icons.bar_chart));
    }
    final total = valores.fold<int>(0, (a, b) => a + b);
    final passo = (valores.length / 8).ceil().clamp(1, 31);
    final largura = valores.length > 20 ? 8.0 : 16.0;
    return Semantics(
      label: 'Gráfico de barras por dia. Total no período: ${reais(total)}. '
          'Maior valor em um dia: ${reais(maximo)}.',
      child: SizedBox(
        height: 220,
        child: BarChart(
          BarChartData(
            maxY: maximo * 1.15,
            minY: 0,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) => FlLine(color: const Color(0x14000000), strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 44,
                  getTitlesWidget: (v, meta) =>
                      Text(_compacto(v), style: const TextStyle(fontSize: 11, color: Colors.black54)),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 24,
                  getTitlesWidget: (v, meta) {
                    final k = v.toInt();
                    if (k < 0 || k >= rotulos.length || k % passo != 0) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(rotulos[k], style: const TextStyle(fontSize: 11, color: Colors.black54)),
                    );
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              enabled: true,
              touchTooltipData: BarTouchTooltipData(
                getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                  '${rotulos[group.x]}\n${reais(rod.toY.round())}',
                  const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            barGroups: [
              for (var k = 0; k < valores.length; k++)
                BarChartGroupData(x: k, barRods: [
                  BarChartRodData(
                    toY: valores[k].toDouble(),
                    color: cor,
                    width: largura,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                  ),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarrasHorizontais extends StatelessWidget {
  final List<ItemRanking> itens;
  final String Function(int) formatar;
  const _BarrasHorizontais({required this.itens, required this.formatar});

  @override
  Widget build(BuildContext context) {
    if (itens.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Text('Sem dados.', style: TextStyle(color: Colors.black54)),
      );
    }
    final maximo = max(1, itens.map((i) => i.valor).reduce(max));
    return Column(children: [
      for (final i in itens)
        MergeSemantics(
          child: Tooltip(
            message: '${i.rotulo}: ${formatar(i.valor)}${i.alerta ? ' (estoque baixo)' : ''}',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                SizedBox(
                  width: 120,
                  child: Text(i.rotulo, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                ),
                Expanded(
                  child: ExcludeSemantics(
                    child: LayoutBuilder(
                      builder: (context, c) => Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          height: 14,
                          width: max(2.0, c.maxWidth * i.valor / maximo),
                          decoration: BoxDecoration(
                            color: i.alerta ? corAlerta : corMarca,
                            borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (i.alerta) const Icon(Icons.warning_amber, size: 16, color: corAlerta),
                SizedBox(
                  width: 84,
                  child: Text(formatar(i.valor),
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ),
        ),
    ]);
  }
}
