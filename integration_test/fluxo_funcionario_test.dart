// Teste de integração: app inteiro com repositórios falsos.
// Rodar com:  flutter test integration_test   (num celular/emulador conectado)

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gella_show/dados/repositorios.dart';
import 'package:gella_show/dados/servicos/observabilidade.dart';
import 'package:gella_show/dominio/modelos.dart';
import 'package:gella_show/main.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../test/fakes.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('funcionário entra com o PIN, aceita a política e vê quanto deve', (tester) async {
    await initializeDateFormatting('pt_BR');
    final venda = vendaExemplo('v1', DateTime.now(), const [
      ItemVenda(produtoId: 'manga', nome: 'Manga', precoCentavos: 400, qtd: 3),
    ]);
    const joaoDevendo = Funcionario(
        id: 'f1',
        nome: 'João Silva',
        telefone: '11912345678',
        compradoCentavos: 1200,
        saldoCentavos: 1200,
        unidadesPendentes: 3);

    await tester.pumpWidget(GellaShowApp(dependencias: [
      Provider<ObservabilidadeServico>.value(value: ObservabilidadeNula()),
      Provider<AuthRepositorio>.value(value: FakeAuth()),
      Provider<ProdutoRepositorio>.value(value: FakeProdutos([manga])),
      Provider<FuncionarioRepositorio>.value(value: FakeFuncionarios([joaoDevendo])),
      Provider<VendaRepositorio>.value(value: FakeVendas([venda])),
      Provider<PagamentoRepositorio>.value(value: FakePagamentos()),
      Provider<AtividadeRepositorio>.value(value: FakeAtividades()),
      Provider<ConsentimentoRepositorio>.value(value: FakeConsentimento()),
    ]));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sou funcionário'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('campo_pin')), '11912345678');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    // Primeiro acesso: consentimento LGPD.
    expect(find.text('Sua privacidade'), findsOneWidget);
    await tester.tap(find.byKey(const Key('aceite_politica')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    expect(find.text('Olá, João!'), findsOneWidget);
    expect(find.textContaining('12,00'), findsWidgets);
    expect(find.text('Manga'), findsOneWidget);
  });
}
