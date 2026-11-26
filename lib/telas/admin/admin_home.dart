import 'package:flutter/material.dart';

import '../../servicos/auth_servico.dart';
import '../../servicos/repositorio.dart';
import '../../widgets/comum.dart';
import 'funcionarios_tela.dart';
import 'pagamentos_tela.dart';
import 'painel_tela.dart';
import 'produtos_tela.dart';
import 'vendas_tela.dart';

class AdminHome extends StatefulWidget {
  const AdminHome({super.key});
  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  int _aba = 0;

  static const _destinos = [
    ('Painel', Icons.insights),
    ('Vendas', Icons.shopping_bag_outlined),
    ('Pagamentos', Icons.payments_outlined),
    ('Funcionários', Icons.people_outline),
    ('Produtos', Icons.icecream),
  ];

  static const _telas = [
    PainelTela(),
    VendasTela(),
    PagamentosTela(),
    FuncionariosTela(),
    ProdutosTela(),
  ];

  @override
  void initState() {
    super.initState();
    repo.garantirProdutosIniciais().catchError((Object e) {
      if (mounted) mostrarErro(context, e);
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final largo = c.maxWidth >= 900;
      final corpo = IndexedStack(index: _aba, children: _telas);
      return Scaffold(
        appBar: AppBar(
          title: const LogoCabecalho(),
          actions: [
            TextButton.icon(
              onPressed: () async {
                final ok = await confirmar(context,
                    titulo: 'Sair?', mensagem: 'Deseja sair da conta de administrador?',
                    botao: 'Sair');
                if (ok) await auth.sair();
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
                    for (final d in _destinos)
                      NavigationRailDestination(icon: Icon(d.$2), label: Text(d.$1)),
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
                destinations: [
                  for (final d in _destinos)
                    NavigationDestination(icon: Icon(d.$2), label: d.$1),
                ],
              ),
      );
    });
  }
}
