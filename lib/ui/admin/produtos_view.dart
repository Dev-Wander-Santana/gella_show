import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../dominio/modelos.dart';
import '../../dominio/regras/validacoes.dart';
import '../comum/formato.dart';
import '../comum/view_model.dart';
import '../comum/widgets.dart';
import '../tema.dart';
import 'produtos_viewmodel.dart';

class ProdutosView extends StatelessWidget {
  const ProdutosView({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (c) => ProdutosViewModel(c.read())..iniciar(),
        child: Consumer<ProdutosViewModel>(
          builder: (context, vm, _) => Scaffold(
            backgroundColor: Colors.transparent,
            floatingActionButton: FloatingActionButton.extended(
              heroTag: 'fab_produtos',
              icon: const Icon(Icons.add),
              label: const Text('Novo produto'),
              onPressed: () => _formProduto(context, vm),
            ),
            body: Column(children: [
              BannerConexao(doCache: vm.doCache, pendente: vm.pendente),
              Expanded(
                child: EstadoView(
                  estado: vm.estado,
                  mensagemErro: vm.mensagemErro,
                  aoTentarDeNovo: vm.iniciar,
                  mensagemVazio: 'Nenhum produto cadastrado.',
                  conteudo: (_) => LimiteLargura(
                    child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 96), children: [
                      Row(children: [
                        Expanded(
                          child: Text('Estoque total: ${vm.estoqueTotal} unidades',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        TextButton.icon(
                          icon: const Icon(Icons.history),
                          label: const Text('Histórico do estoque'),
                          onPressed: () =>
                              Navigator.push(context, MaterialPageRoute(builder: (_) => const MovimentacoesView())),
                        ),
                      ]),
                      for (final cat in vm.porCategoria.entries) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 16, bottom: 6),
                          child: Semantics(
                            header: true,
                            child: Text(cat.key,
                                style: const TextStyle(fontWeight: FontWeight.w700, color: corMarca, fontSize: 16)),
                          ),
                        ),
                        for (final p in cat.value) _CartaoProduto(p, vm),
                      ],
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}

class _CartaoProduto extends StatelessWidget {
  final Produto p;
  final ProdutosViewModel vm;
  const _CartaoProduto(this.p, this.vm);

  @override
  Widget build(BuildContext context) {
    final baixo = vm.estoqueBaixo(p);
    final estreito = MediaQuery.sizeOf(context).width < 520;
    Future<void> entrada() async {
      final r = await _pedirQtdObs(context, titulo: 'Entrada de ${p.nome}', rotulo: 'Quantas unidades chegaram?');
      if (r == null || !context.mounted) return;
      mostrarResultado(context, await vm.entrada(p, r.$1, r.$2));
    }

    return Card(
      elevation: 0,
      color: p.ativo ? Colors.white : Colors.grey.shade100,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.black12)),
      child: ListTile(
        title: Text(p.ativo ? p.nome : '${p.nome} (inativo)'),
        subtitle: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(reais(p.precoCentavos)),
          const Text('  ·  '),
          if (baixo) ...[
            const Icon(Icons.warning_amber, size: 16, color: corAlerta),
            const SizedBox(width: 2),
          ],
          Text('Estoque: ${p.estoque}${baixo ? ' (baixo)' : ''}',
              style: TextStyle(color: baixo ? corAlerta : null, fontWeight: baixo ? FontWeight.w600 : null)),
        ]),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (estreito)
            IconButton.filledTonal(tooltip: 'Entrada no estoque de ${p.nome}', icon: const Icon(Icons.add), onPressed: entrada)
          else
            FilledButton.tonalIcon(icon: const Icon(Icons.add), label: const Text('Entrada'), onPressed: entrada),
          PopupMenuButton<String>(
            tooltip: 'Mais opções de ${p.nome}',
            onSelected: (op) async {
              switch (op) {
                case 'editar':
                  await _formProduto(context, vm, produto: p);
                case 'ajustar':
                  final r = await _pedirQtdObs(context,
                      titulo: 'Ajustar estoque de ${p.nome}',
                      rotulo: 'Quantidade real (contagem)',
                      inicial: p.estoque,
                      permiteZero: true);
                  if (r == null || !context.mounted) return;
                  mostrarResultado(context, await vm.ajustar(p, r.$1, r.$2));
                case 'ativo':
                  mostrarResultado(context, await vm.alternarAtivo(p));
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'editar', child: Text('Editar nome/preço')),
              const PopupMenuItem(value: 'ajustar', child: Text('Ajustar estoque')),
              PopupMenuItem(value: 'ativo', child: Text(p.ativo ? 'Desativar produto' : 'Reativar produto')),
            ],
          ),
        ]),
      ),
    );
  }
}

Future<(int, String)?> _pedirQtdObs(BuildContext context,
    {required String titulo, required String rotulo, int? inicial, bool permiteZero = false}) {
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
              validator: (v) => Validacoes.quantidade(v, minimo: permiteZero ? 0 : 1, maximo: 100000),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: obs,
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'Observação (opcional)'),
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            if (chave.currentState!.validate()) Navigator.pop(ctx, (int.parse(qtd.text), obs.text.trim()));
          },
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
}

Future<void> _formProduto(BuildContext context, ProdutosViewModel vm, {Produto? produto}) {
  final nome = TextEditingController(text: produto?.nome ?? '');
  final cat = TextEditingController(text: produto?.categoria ?? '');
  final preco = TextEditingController(text: produto == null ? '' : centavosParaTexto(produto.precoCentavos));
  final chave = GlobalKey<FormState>();

  return showDialog<void>(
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
              validator: Validacoes.nome,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: cat,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Categoria', hintText: 'Ex.: Trufados, Fruta de Verdade, Potes'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: preco,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Preço', prefixText: 'R\$ '),
              validator: Validacoes.preco,
            ),
            if (produto != null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Mudar o preço vale só para as próximas vendas.',
                    style: TextStyle(fontSize: 12, color: Colors.black54)),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () async {
            if (!chave.currentState!.validate()) return;
            final Resultado r = await vm.salvar(
                existente: produto,
                nome: nome.text,
                categoria: cat.text,
                preco: Validacoes.textoParaCentavos(preco.text)!);
            if (ctx.mounted && mostrarResultado(ctx, r)) Navigator.pop(ctx);
          },
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
}

class MovimentacoesView extends StatelessWidget {
  const MovimentacoesView({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (c) => MovimentacoesViewModel(c.read())..iniciar(),
        child: Consumer<MovimentacoesViewModel>(
          builder: (context, vm, _) => Scaffold(
            appBar: AppBar(title: const Text('Histórico do estoque')),
            body: Column(children: [
              BannerConexao(doCache: vm.doCache, pendente: vm.pendente),
              Expanded(
                child: EstadoView(
                  estado: vm.estado,
                  mensagemErro: vm.mensagemErro,
                  aoTentarDeNovo: vm.reiniciar,
                  mensagemVazio: 'Nenhuma movimentação ainda.',
                  conteudo: (_) => LimiteLargura(
                    largura: 800,
                    child: ListView.separated(
                      itemCount: vm.itens.length + 1,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        if (i == vm.itens.length) {
                          return BotaoCarregarMais(
                              visivel: vm.temMais, carregando: vm.carregandoMais, aoTocar: vm.carregarMais);
                        }
                        final m = vm.itens[i];
                        final entra = m.qtd > 0;
                        return ListTile(
                          leading: Icon(entra ? Icons.south_west : Icons.north_east,
                              color: entra ? corSucesso : corMarca),
                          title: Text(m.produtoNome),
                          subtitle: Text([m.tipoTexto, dataHora(m.data), if (m.obs.isNotEmpty) m.obs].join(' · ')),
                          trailing: Text(entra ? '+${m.qtd}' : '${m.qtd}',
                              style: TextStyle(fontWeight: FontWeight.w700, color: entra ? corSucesso : corMarca)),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}
