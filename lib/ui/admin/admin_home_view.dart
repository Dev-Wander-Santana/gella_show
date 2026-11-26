import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../dados/repositorios.dart';
import '../comum/formato.dart';
import '../comum/widgets.dart';
import '../inicio/portao_viewmodel.dart';
import '../privacidade/consentimento_view.dart';
import 'atividades_view.dart';
import 'funcionarios_view.dart';
import 'pagamentos_view.dart';
import 'painel_view.dart';
import 'produtos_view.dart';
import 'vendas_view.dart';

class AdminHomeView extends StatefulWidget {
  const AdminHomeView({super.key});
  @override
  State<AdminHomeView> createState() => _AdminHomeViewState();
}

class _AdminHomeViewState extends State<AdminHomeView> {
  int _aba = 0;

  static const _destinos = [
    ('Painel', Icons.insights),
    ('Vendas', Icons.shopping_bag_outlined),
    ('Pagamentos', Icons.payments_outlined),
    ('Funcionários', Icons.people_outline),
    ('Produtos', Icons.icecream),
  ];

  static const _telas = [PainelView(), VendasView(), PagamentosView(), FuncionariosView(), ProdutosView()];

  @override
  void initState() {
    super.initState();
    context.read<ProdutoRepositorio>().garantirProdutosIniciais().catchError((Object e) {
      if (mounted) mostrarAviso(context, mensagemDeErro(e), erro: true);
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final largo = c.maxWidth >= 900;
        final corpo = IndexedStack(index: _aba, children: _telas);
        return Scaffold(
          appBar: AppBar(
            title: const LogoCabecalho(),
            actions: [
              IconButton(
                tooltip: 'Registro de atividades',
                icon: const Icon(Icons.history),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AtividadesView())),
              ),
              IconButton(
                tooltip: 'Configurações e privacidade',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ConfiguracoesView(podeExcluirConta: false))),
              ),
              TextButton.icon(
                onPressed: () async {
                  final ok = await confirmar(context,
                      titulo: 'Sair?', mensagem: 'Deseja sair da conta de administrador?', botao: 'Sair');
                  if (ok && context.mounted) await context.read<PortaoViewModel>().sair();
                },
                icon: const Icon(Icons.logout),
                label: const Text('Sair'),
              ),
            ],
          ),
          body: largo
              ? Row(children: [
                  NavigationRail(
                    selectedIndex: _aba,
                    onDestinationSelected: (i) => setState(() => _aba = i),
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      for (final d in _destinos) NavigationRailDestination(icon: Icon(d.$2), label: Text(d.$1)),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: corpo),
                ])
              : corpo,
          bottomNavigationBar: largo
              ? null
              : NavigationBar(
                  selectedIndex: _aba,
                  onDestinationSelected: (i) => setState(() => _aba = i),
                  destinations: [for (final d in _destinos) NavigationDestination(icon: Icon(d.$2), label: d.$1)],
                ),
        );
      });
}
