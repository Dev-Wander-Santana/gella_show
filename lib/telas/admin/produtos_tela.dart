import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../modelos.dart';
import '../../servicos/repositorio.dart';
import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comum.dart';

class ProdutosTela extends StatefulWidget {
  const ProdutosTela({super.key});
  @override
  State<ProdutosTela> createState() => _ProdutosTelaState();
}

class _ProdutosTelaState extends State<ProdutosTela> {
  late final Stream<List<Produto>> _prods = repo.produtos();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_produtos',
        icon: const Icon(Icons.add),
        label: const Text('Novo produto'),
        onPressed: () => abrirFormProduto(context),
      ),
      body: LimiteLargura(
        child: StreamBuilder<List<Produto>>(
          stream: _prods,
          builder: (context, s) {
            if (s.hasError) return Mensagem(mensagemDe(s.error!));
            if (!s.hasData) return const Carregando();
            final prods = s.data!;
            final categorias = <String, List<Produto>>{};
            for (final p in prods) {
              categorias.putIfAbsent(p.categoria, () => []).add(p);
            }
            final totalUn = prods.where((p) => p.ativo).fold<int>(0, (t, p) => t + p.estoque);
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                Row(children: [
                  Expanded(
                    child: Text('Estoque total: $totalUn unidades',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.history),
                    label: const Text('Histórico do estoque'),
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const MovimentacoesTela())),
                  ),
                ]),
                for (final cat in categorias.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 6),
                    child: Text(cat.key,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, color: corMarca, fontSize: 16)),
                  ),
                  for (final p in cat.value) _CartaoProduto(p),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CartaoProduto extends StatelessWidget {
  final Produto p;
  const _CartaoProduto(this.p);

  @override
  Widget build(BuildContext context) {
    final baixo = p.ativo && p.estoque <= limiteEstoqueBaixo;
    final estreito = MediaQuery.sizeOf(context).width < 520;
    Future<void> entrada() async {
      final r = await _pedirQtdObs(context,
          titulo: 'Entrada de ${p.nome}', rotulo: 'Quantas unidades chegaram?');
      if (r == null || !context.mounted) return;
      await executar(context, () => repo.entradaEstoque(p, r.$1, r.$2),
          sucesso: '+${r.$1} ${p.nome}');
    }
    return Card(
      elevation: 0,
      color: p.ativo ? Colors.white : Colors.grey.shade100,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Colors.black12)),
      child: ListTile(
        title: Text(p.ativo ? p.nome : '${p.nome} (inativo)'),
        subtitle: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(reais(p.precoCentavos)),
          const Text('  ·  '),
          if (baixo) ...[
            Icon(Icons.warning_amber, size: 16, color: Colors.orange.shade800),
            const SizedBox(width: 2),
          ],
          Text('Estoque: ${p.estoque}${baixo ? ' (baixo)' : ''}',
              style: TextStyle(
                  color: baixo ? Colors.orange.shade900 : null,
                  fontWeight: baixo ? FontWeight.w600 : null)),
        ]),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (estreito)
            IconButton.filledTonal(
              tooltip: 'Entrada no estoque',
              icon: const Icon(Icons.add),
              onPressed: entrada,
            )
          else
            FilledButton.tonalIcon(
              icon: const Icon(Icons.add),
              label: const Text('Entrada'),
              onPressed: entrada,
            ),
          PopupMenuButton<String>(
            onSelected: (op) async {
              switch (op) {
                case 'editar':
                  await abrirFormProduto(context, produto: p);
                case 'ajustar':
                  final r = await _pedirQtdObs(context,
                      titulo: 'Ajustar estoque de ${p.nome}',
                      rotulo: 'Quantidade real (contagem)',
                      inicial: p.estoque,
                      permiteZero: true);
                  if (r == null || !context.mounted) return;
                  await executar(context, () => repo.ajustarEstoque(p, r.$1, r.$2),
                      sucesso: 'Estoque ajustado');
                case 'ativo':
                  await executar(context, () => repo.alterarAtivoProduto(p, !p.ativo));
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'editar', child: Text('Editar nome/preço')),
              const PopupMenuItem(value: 'ajustar', child: Text('Ajustar estoque')),
              PopupMenuItem(
                  value: 'ativo', child: Text(p.ativo ? 'Desativar produto' : 'Reativar produto')),
            ],
          ),
        ]),
      ),
    );
  }
}

Future<(int, String)?> _pedirQtdObs(BuildContext context,
    {required String titulo,
    required String rotulo,
    int? inicial,
    bool permiteZero = false}) {
  final qtd = TextEditingController(text: inicial?.toString() ?? '');
  final obs = TextEditingController();
  final chave = GlobalKey<FormState>();
  return showDialog<(int, String)>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: SizedBox(
        width: 380,
        child: Form(
          key: chave,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: qtd,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: rotulo),
              validator: (v) {
                final n = int.tryParse(v ?? '');
                if (n == null) return 'Informe um número';
                if (!permiteZero && n <= 0) return 'Deve ser maior que zero';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: obs,
              decoration: const InputDecoration(labelText: 'Observação (opcional)'),
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            if (chave.currentState!.validate()) {
              Navigator.pop(ctx, (int.parse(qtd.text), obs.text.trim()));
            }
          },
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
}

Future<void> abrirFormProduto(BuildContext context, {Produto? produto}) async {
  final nome = TextEditingController(text: produto?.nome ?? '');
  final cat = TextEditingController(text: produto?.categoria ?? '');
  final preco = TextEditingController(
      text: produto == null ? '' : centavosParaTexto(produto.precoCentavos));
  final chave = GlobalKey<FormState>();

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(produto == null ? 'Novo produto' : 'Editar produto'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: chave,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: nome,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nome / sabor'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Informe o nome' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: cat,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Categoria',
                hintText: 'Ex.: Trufados, Fruta de Verdade, Potes',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: preco,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Preço', prefixText: 'R\$ '),
              validator: (v) {
                final c = textoParaCentavos(v ?? '');
                return c == null || c <= 0 ? 'Preço inválido' : null;
              },
            ),
            if (produto != null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Mudar o preço vale só para as próximas vendas.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () async {
            if (!chave.currentState!.validate()) return;
            final ok = await executar(
              ctx,
              () => repo.salvarProduto(
                existente: produto,
                nome: nome.text,
                categoria: cat.text,
                precoCentavos: textoParaCentavos(preco.text)!,
              ),
              sucesso: 'Produto salvo',
            );
            if (ok && ctx.mounted) Navigator.pop(ctx);
          },
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
}

class MovimentacoesTela extends StatefulWidget {
  const MovimentacoesTela({super.key});
  @override
  State<MovimentacoesTela> createState() => _MovimentacoesTelaState();
}

class _MovimentacoesTelaState extends State<MovimentacoesTela> {
  late final Stream<List<Movimentacao>> _movs = repo.movimentacoes();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Histórico do estoque')),
      body: LimiteLargura(
        largura: 800,
        child: StreamBuilder<List<Movimentacao>>(
          stream: _movs,
          builder: (context, s) {
            if (s.hasError) return Mensagem(mensagemDe(s.error!));
            if (!s.hasData) return const Carregando();
            final movs = s.data!;
            if (movs.isEmpty) return const Mensagem('Nenhuma movimentação ainda.');
            return ListView.separated(
              itemCount: movs.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final m = movs[i];
                final entra = m.qtd > 0;
                return ListTile(
                  leading: Icon(entra ? Icons.south_west : Icons.north_east,
                      color: entra ? Colors.green.shade800 : corMarca),
                  title: Text(m.produtoNome),
                  subtitle: Text([
                    m.tipoTexto,
                    dataHora(m.data),
                    if (m.obs.isNotEmpty) m.obs,
                  ].join(' · ')),
                  trailing: Text(entra ? '+${m.qtd}' : '${m.qtd}',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: entra ? Colors.green.shade800 : corMarca)),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
