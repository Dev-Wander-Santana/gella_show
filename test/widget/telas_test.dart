import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gella_show/dados/repositorios.dart';
import 'package:gella_show/dados/servicos/observabilidade.dart';
import 'package:gella_show/dominio/erros.dart';
import 'package:gella_show/ui/comum/view_model.dart';
import 'package:gella_show/ui/comum/widgets.dart';
import 'package:gella_show/ui/inicio/inicio_view.dart';
import 'package:gella_show/ui/inicio/login_viewmodel.dart';
import 'package:gella_show/ui/privacidade/consentimento_view.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../fakes.dart';

Widget comDependencias(Widget filho, {FakeAuth? auth}) => MultiProvider(
      providers: [
        Provider<AuthRepositorio>.value(value: auth ?? (FakeAuth()..uid = 'f1')),
        Provider<AtividadeRepositorio>.value(value: FakeAtividades()),
        Provider<ConsentimentoRepositorio>.value(value: FakeConsentimento()),
        Provider<ObservabilidadeServico>.value(value: obsNula()),
      ],
      child: MaterialApp(home: filho),
    );

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  testWidgets('login do funcionário mostra o erro vindo da ViewModel', (tester) async {
    final auth = FakeAuth()..erroLogin = const ErroNegocio('PIN de acesso não encontrado.');
    await tester.pumpWidget(comDependencias(
      ChangeNotifierProvider(
        create: (c) => LoginViewModel(c.read(), c.read(), c.read()),
        child: const LoginFuncionarioView(),
      ),
      auth: auth,
    ));
    await tester.enterText(find.byKey(const Key('campo_pin')), '11999999999');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(find.text('PIN de acesso não encontrado.'), findsOneWidget);
  });

  testWidgets('consentimento: "Continuar" só libera após aceitar a política', (tester) async {
    var concluiu = false;
    await tester.pumpWidget(comDependencias(ConsentimentoView(aoConcluir: () async => concluiu = true)));
    await tester.pumpAndSettle();

    final botao = find.widgetWithText(FilledButton, 'Continuar');
    expect(tester.widget<FilledButton>(botao).onPressed, isNull);

    // Opcionais começam desligados.
    for (final s in tester.widgetList<SwitchListTile>(find.byType(SwitchListTile))) {
      expect(s.value, isFalse);
    }

    await tester.tap(find.byKey(const Key('aceite_politica')));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(botao).onPressed, isNotNull);

    await tester.tap(botao);
    await tester.pumpAndSettle();
    expect(concluiu, isTrue);
  });

  testWidgets('seletor de quantidade respeita o máximo', (tester) async {
    var valor = 1;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => SeletorQuantidade(
            valor: valor,
            maximo: 2,
            rotulo: 'Manga',
            aoMudar: (n) => setState(() => valor = n),
          ),
        ),
      ),
    ));
    await tester.tap(find.byTooltip('Aumentar Manga'));
    await tester.pump();
    expect(valor, 2);
    expect(tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.add)).onPressed, isNull);
  });

  testWidgets('EstadoView mostra vazio, erro (com tentar de novo) e conteúdo', (tester) async {
    var tentou = false;
    Widget montar(EstadoTela e) => MaterialApp(
          home: Scaffold(
            body: EstadoView(
              estado: e,
              mensagemVazio: 'Nada aqui',
              mensagemErro: 'Falhou',
              aoTentarDeNovo: () => tentou = true,
              conteudo: (_) => const Text('Conteúdo'),
            ),
          ),
        );

    await tester.pumpWidget(montar(EstadoTela.vazio));
    expect(find.text('Nada aqui'), findsOneWidget);

    await tester.pumpWidget(montar(EstadoTela.erro));
    expect(find.text('Falhou'), findsOneWidget);
    await tester.tap(find.text('Tentar de novo'));
    expect(tentou, isTrue);

    await tester.pumpWidget(montar(EstadoTela.sucesso));
    expect(find.text('Conteúdo'), findsOneWidget);
  });

  testWidgets('banner avisa quando os dados vêm do cache', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: BannerConexao(doCache: true, pendente: false))));
    expect(find.textContaining('Sem conexão'), findsOneWidget);
  });

  testWidgets('acessibilidade: tela inicial atende às diretrizes de toque e contraste', (tester) async {
    final semantica = tester.ensureSemantics();
    await tester.pumpWidget(comDependencias(const InicioView()));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantica.dispose();
  });
}
