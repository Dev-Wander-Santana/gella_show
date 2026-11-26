import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../modelos.dart';
import '../../servicos/repositorio.dart';
import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comum.dart';

/// Dashboard do administrador.
class PainelTela extends StatefulWidget {
  const PainelTela({super.key});
  @override
  State<PainelTela> createState() => _PainelTelaState();
}

class _PainelTelaState extends State<PainelTela> {
  int _periodo = 7; // dias; 0 = este mês
  late DateTime _inicio;
  late Stream<List<Venda>> _vendas;
  late Stream<List<Pagamento>> _pags;
  late final Stream<List<Funcionario>> _funcs = repo.funcionarios();
  late final Stream<List<Produto>> _prods = repo.produtos();

  @override
  void initState() {
    super.initState();
    _definirPeriodo(_periodo);
  }

  void _definirPeriodo(int p) {
    final hoje = DateTime.now();
    final inicioHoje = DateTime(hoje.year, hoje.month, hoje.day);
    _periodo = p;
    _inicio = p == 0
        ? DateTime(hoje.year, hoje.month, 1)
        : inicioHoje.subtract(Duration(days: p - 1));
    _vendas = repo.vendasDesde(_inicio);
    _pags = repo.pagamentosDesde(_inicio);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Venda>>(
      stream: _vendas,
      builder: (context, sv) => StreamBuilder<List<Pagamento>>(
        stream: _pags,
        builder: (context, sp) => StreamBuilder<List<Funcionario>>(
          stream: _funcs,
          builder: (context, sf) => StreamBuilder<List<Produto>>(
            stream: _prods,
            builder: (context, spr) {
              final erro = sv.error ?? sp.error ?? sf.error ?? spr.error;
              if (erro != null) return Mensagem(mensagemDe(erro), icone: Icons.cloud_off);
              if (!sv.hasData || !sp.hasData || !sf.hasData || !spr.hasData) {
                return const Carregando();
              }
              return _conteudo(sv.data!, sp.data!, sf.data!, spr.data!);
            },
          ),
        ),
      ),
    );
  }

  Widget _conteudo(List<Venda> vendas, List<Pagamento> pags, List<Funcionario> funcs,
      List<Produto> prods) {
    // Dias do período
    final hoje = DateTime.now();
    final fim = DateTime(hoje.year, hoje.month, hoje.day);
    final dias = <DateTime>[];
    for (var d = _inicio; !d.isAfter(fim); d = DateTime(d.year, d.month, d.day + 1)) {
      dias.add(d);
    }
    int idx(DateTime t) => DateTime(t.year, t.month, t.day).difference(_inicio).inDays;

    final vendidoDia = List<int>.filled(dias.length, 0);
    final recebidoDia = List<int>.filled(dias.length, 0);
    final porProduto = <String, int>{};
    var totalVendido = 0, unidadesVendidas = 0, totalRecebido = 0;

    for (final v in vendas) {
      final i = idx(v.data);
      if (i >= 0 && i < dias.length) vendidoDia[i] += v.totalCentavos;
      totalVendido += v.totalCentavos;
      unidadesVendidas += v.unidades;
      for (final it in v.itens) {
        porProduto[it.nome] = (porProduto[it.nome] ?? 0) + it.qtd;
      }
    }
    for (final p in pags) {
      final i = idx(p.data);
      if (i >= 0 && i < dias.length) recebidoDia[i] += p.totalCentavos;
      totalRecebido += p.totalCentavos;
    }

    final aReceber = funcs.fold<int>(0, (t, f) => t + f.saldoCentavos);
    final devedores = funcs.where((f) => f.saldoCentavos > 0).length;
    final ativos = prods.where((p) => p.ativo).toList();
    final estoqueTotal = ativos.fold<int>(0, (t, p) => t + p.estoque);
    final baixos = ativos.where((p) => p.estoque <= limiteEstoqueBaixo).length;

    final maisVendidos = porProduto.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final topDevedores = funcs.where((f) => f.saldoCentavos > 0).toList()
      ..sort((a, b) => b.saldoCentavos.compareTo(a.saldoCentavos));

    final rotulos = dias.map(diaMes).toList();

    return LimiteLargura(
      largura: 1200,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Painel', style: Theme.of(context).textTheme.headlineSmall),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 7, label: Text('7 dias')),
                  ButtonSegment(value: 15, label: Text('15 dias')),
                  ButtonSegment(value: 30, label: Text('30 dias')),
                  ButtonSegment(value: 0, label: Text('Este mês')),
                ],
                selected: {_periodo},
                onSelectionChanged: (s) => setState(() => _definirPeriodo(s.first)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GradeCartoes(filhos: [
            CartaoValor(
              titulo: 'Vendido no período',
              valor: reais(totalVendido),
              detalhe: '$unidadesVendidas unidades',
              icone: Icons.shopping_bag_outlined,
            ),
            CartaoValor(
              titulo: 'Recebido no período',
              valor: reais(totalRecebido),
              detalhe: '${pags.length} pagamentos',
              icone: Icons.payments_outlined,
            ),
            CartaoValor(
              titulo: 'Total a receber',
              valor: reais(aReceber),
              detalhe: '$devedores funcionários devendo',
              icone: Icons.account_balance_wallet_outlined,
              destaque: true,
            ),
            CartaoValor(
              titulo: 'Estoque atual',
              valor: '$estoqueTotal un',
              detalhe: baixos > 0 ? '$baixos produtos com estoque baixo' : 'Nenhum produto baixo',
              icone: Icons.inventory_2_outlined,
            ),
          ]),
          const SizedBox(height: 16),
          _Bloco(
            titulo: 'Vendas por dia (R\$)',
            child: _GraficoDias(valores: vendidoDia, rotulos: rotulos, cor: corMarca),
          ),
          _Bloco(
            titulo: 'Recebido por dia (R\$)',
            child: _GraficoDias(
                valores: recebidoDia, rotulos: rotulos, cor: Colors.green.shade700),
          ),
          LayoutBuilder(builder: (context, c) {
            final blocos = [
              _Bloco(
                titulo: 'Mais vendidos no período (unidades)',
                child: _BarrasHorizontais(itens: [
                  for (final e in maisVendidos.take(10))
                    _ItemBarra(e.key, e.value, '${e.value} un'),
                ]),
              ),
              _Bloco(
                titulo: 'Estoque por produto',
                child: _BarrasHorizontais(itens: [
                  for (final p in ativos)
                    _ItemBarra(p.nome, p.estoque, '${p.estoque} un',
                        alerta: p.estoque <= limiteEstoqueBaixo),
                ]),
              ),
              _Bloco(
                titulo: 'Quem mais deve',
                child: _BarrasHorizontais(itens: [
                  for (final f in topDevedores.take(10))
                    _ItemBarra(f.nome, f.saldoCentavos, reais(f.saldoCentavos)),
                ]),
              ),
            ];
            if (c.maxWidth < 900) return Column(children: blocos);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < blocos.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(child: blocos[i]),
                ],
              ],
            );
          }),
        ],
      ),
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
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Colors.black12)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              child,
            ],
          ),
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
      return const SizedBox(
        height: 120,
        child: Mensagem('Sem movimento no período.', icone: Icons.bar_chart),
      );
    }
    final passo = (valores.length / 8).ceil().clamp(1, 31);
    final largura = valores.length > 20 ? 8.0 : 16.0;
    return SizedBox(
      height: 220,
      child: BarChart(
        BarChartData(
          maxY: maximo * 1.15,
          minY: 0,
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: const Color(0x14000000), strokeWidth: 1),
          ),
          titlesData: FlTitlesData(
            topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 44,
                getTitlesWidget: (v, meta) => Text(_compacto(v),
                    style: const TextStyle(fontSize: 11, color: Colors.black54)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                getTitlesWidget: (v, meta) {
                  final i = v.toInt();
                  if (i < 0 || i >= rotulos.length || i % passo != 0) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(rotulos[i],
                        style: const TextStyle(fontSize: 11, color: Colors.black54)),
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
            for (var i = 0; i < valores.length; i++)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: valores[i].toDouble(),
                  color: cor,
                  width: largura,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}

class _ItemBarra {
  final String rotulo;
  final int valor;
  final String texto;
  final bool alerta;
  const _ItemBarra(this.rotulo, this.valor, this.texto, {this.alerta = false});
}

/// Barras horizontais simples (ranking, estoque).
class _BarrasHorizontais extends StatelessWidget {
  final List<_ItemBarra> itens;
  const _BarrasHorizontais({required this.itens});

  @override
  Widget build(BuildContext context) {
    if (itens.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Text('Sem dados.', style: TextStyle(color: Colors.black54)),
      );
    }
    final maximo = max(1, itens.map((i) => i.valor).reduce(max));
    return Column(
      children: [
        for (final i in itens)
          Tooltip(
            message: '${i.rotulo}: ${i.texto}',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                SizedBox(
                  width: 120,
                  child: Text(i.rotulo,
                      overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) => Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        height: 14,
                        width: max(2.0, c.maxWidth * i.valor / maximo),
                        decoration: BoxDecoration(
                          color: i.alerta ? Colors.orange.shade700 : corMarca,
                          borderRadius:
                              const BorderRadius.horizontal(right: Radius.circular(4)),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (i.alerta)
                  Icon(Icons.warning_amber, size: 16, color: Colors.orange.shade800),
                SizedBox(
                  width: 84,
                  child: Text(i.texto,
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ),
      ],
    );
  }
}
