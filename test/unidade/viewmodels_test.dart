import 'package:flutter_test/flutter_test.dart';
import 'package:gella_show/dados/repositorios.dart';
import 'package:gella_show/dominio/erros.dart';
import 'package:gella_show/dominio/modelos.dart';
import 'package:gella_show/ui/admin/nova_venda_viewmodel.dart';
import 'package:gella_show/ui/comum/listas_viewmodels.dart';
import 'package:gella_show/ui/comum/view_model.dart';
import 'package:gella_show/ui/inicio/login_viewmodel.dart';
import 'package:gella_show/ui/inicio/portao_viewmodel.dart';
import 'package:gella_show/ui/privacidade/privacidade_viewmodel.dart';

import '../fakes.dart';

Future<void> esperar() => Future<void>.delayed(Duration.zero);

void main() {
  group('LoginViewModel', () {
    test('login certo registra a atividade', () async {
      final atividades = FakeAtividades();
      final vm = LoginViewModel(FakeAuth(), atividades, obsNula());
      expect(await vm.entrarFuncionario('11912345678'), isTrue);
      expect(atividades.acoes, ['login']);
      expect(vm.erro, isNull);
    });

    test('login errado mostra a mensagem e não registra', () async {
      final atividades = FakeAtividades();
      final auth = FakeAuth()..erroLogin = const ErroNegocio('Dados de acesso inválidos.');
      final vm = LoginViewModel(auth, atividades, obsNula());
      expect(await vm.entrarFuncionario('11912345678'), isFalse);
      expect(vm.erro, 'Dados de acesso inválidos.');
      expect(atividades.acoes, isEmpty);
    });
  });

  group('PortaoViewModel', () {
    test('sem sessão vai para o início; com sessão pede consentimento', () async {
      final auth = FakeAuth();
      final consent = FakeConsentimento();
      final vm = PortaoViewModel(auth, consent, FakeAtividades(), obsNula())..iniciar();
      await esperar();
      expect(vm.destino, Destino.inicio);

      await auth.entrarFuncionario('11912345678');
      await esperar();
      await esperar();
      expect(vm.destino, Destino.consentimento);

      consent.dados['f1'] = const Consentimento(
          analytics: false, crashlytics: false, versaoPolitica: ConsentimentoRepositorio.versaoPoliticaAtual);
      await vm.reavaliar();
      expect(vm.destino, Destino.funcionario);
    });

    test('admin com e-mail não verificado vai para a verificação', () async {
      final auth = FakeAuth()
        ..perfil = Perfil.admin
        ..verificar = true
        ..uid = 'admin';
      final vm = PortaoViewModel(auth, FakeConsentimento(), FakeAtividades(), obsNula())..iniciar();
      await esperar();
      await esperar();
      expect(vm.destino, Destino.verificarEmail);
    });
  });

  group('PrivacidadeViewModel', () {
    test('sem aceitar a política não salva; caixas começam desmarcadas', () async {
      final auth = FakeAuth()..uid = 'f1';
      final repo = FakeConsentimento();
      final vm = PrivacidadeViewModel(auth, repo, obsNula());
      await vm.carregar();
      expect(vm.aceitePolitica, isFalse);
      expect(vm.analytics, isFalse);
      expect(vm.crashlytics, isFalse);
      expect((await vm.salvar()).ok, isFalse);

      vm.marcarPolitica(true);
      vm.marcarAnalytics(true);
      expect((await vm.salvar()).ok, isTrue);
      expect(repo.dados['f1']!.analytics, isTrue);
      expect(repo.dados['f1']!.crashlytics, isFalse);
    });
  });

  group('NovaVendaViewModel', () {
    test('respeita o estoque e salva com a regra de domínio', () async {
      final vendas = FakeVendas([], produtos: {'manga': manga});
      final vm = NovaVendaViewModel(vendas, FakeProdutos([manga]), FakeFuncionarios([joao]), obsNula(),
          funcionarioId: 'f1')
        ..iniciar();
      await esperar();
      expect(vm.estado, EstadoTela.sucesso);

      vm.mudarQtd(manga, 999);
      expect(vm.qtd(manga), 20); // limitado ao estoque
      vm.mudarQtd(manga, 3);
      expect(vm.total, 1200);

      final r = await vm.salvar();
      expect(r.ok, isTrue);
      expect(vendas.registradas, 1);
    });

    test('offline: avisa que será enviado depois', () async {
      final vendas = FakeVendas([], produtos: {'manga': manga})..offline = true;
      final vm = NovaVendaViewModel(vendas, FakeProdutos([manga]), FakeFuncionarios([joao]), obsNula(),
          funcionarioId: 'f1')
        ..iniciar();
      await esperar();
      vm.mudarQtd(manga, 1);
      final r = await vm.salvar();
      expect(r.ok, isTrue);
      expect(r.mensagem, contains('Sem internet'));
    });
  });

  group('Paginação', () {
    test('carregar mais pede a próxima página', () async {
      final lista = [
        for (var i = 0; i < 45; i++)
          vendaExemplo('v$i', DateTime(2026, 1, 1).add(Duration(hours: i)), [
            const ItemVenda(produtoId: 'manga', nome: 'Manga', precoCentavos: 400, qtd: 1),
          ]),
      ];
      final repo = FakeVendas(lista);
      final vm = VendasListaViewModel(repo, obsNula())..iniciar();
      await esperar();
      expect(vm.itens, hasLength(30));
      expect(vm.temMais, isTrue);
      vm.carregarMais();
      await esperar();
      expect(vm.itens, hasLength(45));
      expect(vm.temMais, isFalse);
      expect(repo.limitesPedidos, [30, 60]);
      vm.dispose(); // cancela o listener
    });

    test('estado vazio e indicação de cache', () async {
      final vm = VendasListaViewModel(FakeVendas([])..offline = true, obsNula())..iniciar();
      await esperar();
      expect(vm.estado, EstadoTela.vazio);
      expect(vm.doCache, isTrue);
    });
  });
}
