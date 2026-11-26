// Implementações falsas (em memória) dos repositórios, usadas nos testes.
// Mostram que a fonte de dados pode ser trocada sem mudar Views nem ViewModels.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gella_show/dados/repositorios.dart';
import 'package:gella_show/dados/servicos/observabilidade.dart';
import 'package:gella_show/dominio/erros.dart';
import 'package:gella_show/dominio/modelos.dart';
import 'package:gella_show/dominio/regras/montagem_venda.dart';

class FakeAuth extends Fake implements AuthRepositorio {
  final _sessao = StreamController<String?>.broadcast();
  String? uid;
  Perfil perfil = Perfil.funcionario;
  bool verificar = false;
  Object? erroLogin;
  int excluiuConta = 0;

  void _entrar(String id) {
    uid = id;
    _sessao.add(id);
  }

  @override
  Stream<String?> get sessao async* {
    yield uid;
    yield* _sessao.stream;
  }

  @override
  String? get uidAtual => uid;
  @override
  String? get emailAtual => 'admin@teste.com';
  @override
  bool get precisaVerificarEmail => verificar;
  @override
  Future<Perfil> perfilDe(String uid) async => perfil;

  @override
  Future<void> entrarFuncionario(String pin) async {
    if (erroLogin != null) throw erroLogin!;
    if (pin.length < 10) throw const ErroNegocio('PIN de acesso inválido.');
    _entrar('f1');
  }

  @override
  Future<void> entrarAdmin(String email, String senha) async {
    if (erroLogin != null) throw erroLogin!;
    perfil = Perfil.admin;
    _entrar('admin');
  }

  @override
  Future<void> entrarComGoogle() => entrarAdmin('', '');

  @override
  Future<void> recuperarSenha(String email) async {}

  @override
  Future<void> sair() async {
    uid = null;
    _sessao.add(null);
  }

  @override
  Future<void> excluirMinhaConta() async {
    excluiuConta++;
  }
}

class FakeConsentimento extends Fake implements ConsentimentoRepositorio {
  final Map<String, Consentimento> dados = {};
  @override
  Future<Consentimento?> carregar(String uid) async => dados[uid];
  @override
  Future<void> salvar(String uid, Consentimento c) async {
    dados[uid] = c;
  }
}

class FakeAtividades extends Fake implements AtividadeRepositorio {
  final List<String> acoes = [];
  @override
  Future<void> registrar(String acao, String entidade, {String entidadeId = '', String detalhe = ''}) async {
    acoes.add(acao);
  }
  @override
  Stream<Fluxo<List<Atividade>>> atividades({required int limite}) => Stream.value(const Fluxo([]));
}

class FakeFuncionarios extends Fake implements FuncionarioRepositorio {
  final List<Funcionario> lista;
  FakeFuncionarios(this.lista);
  final List<String> criados = [];

  @override
  Stream<Fluxo<List<Funcionario>>> funcionarios() => Stream.value(Fluxo(List.of(lista)));
  @override
  Stream<Fluxo<Funcionario?>> funcionario(String id) =>
      Stream.value(Fluxo(lista.where((f) => f.id == id).firstOrNull));
  @override
  Future<void> criar({required String nome, required String telefone}) async {
    criados.add(nome);
  }
}

class FakeProdutos extends Fake implements ProdutoRepositorio {
  final List<Produto> lista;
  FakeProdutos(this.lista);
  @override
  Stream<Fluxo<List<Produto>>> produtos() => Stream.value(Fluxo(List.of(lista)));
  @override
  Future<void> garantirProdutosIniciais() async {}
}

class FakeVendas extends Fake implements VendaRepositorio {
  final List<Venda> lista;
  final Map<String, Produto> produtos;
  FakeVendas(this.lista, {this.produtos = const {}});

  final List<int> limitesPedidos = [];
  int registradas = 0;
  bool offline = false;

  @override
  Stream<Fluxo<List<Venda>>> vendas({required int limite, String? funcionarioId}) {
    limitesPedidos.add(limite);
    final l = lista.where((v) => funcionarioId == null || v.funcionarioId == funcionarioId).take(limite).toList();
    return Stream.value(Fluxo(l, doCache: offline, pendente: offline));
  }

  @override
  Stream<Fluxo<List<Venda>>> vendasEmAbertoAoVivo(String funcionarioId) => Stream.value(Fluxo(
      lista.where((v) => v.funcionarioId == funcionarioId && v.status != StatusVenda.quitada).toList()));

  @override
  Stream<Fluxo<List<Venda>>> vendasDesde(DateTime inicio) =>
      Stream.value(Fluxo(lista.where((v) => !v.data.isBefore(inicio)).toList()));

  @override
  Future<bool> registrar(
      {required Funcionario funcionario, required Map<String, int> qtdPorProduto, required DateTime data}) async {
    // usa a mesma regra de domínio do repositório real
    final calc = MontagemVenda.nova(qtdPorProduto, produtos);
    lista.add(Venda(
        id: 'v${lista.length + 1}',
        funcionarioId: funcionario.id,
        funcionarioNome: funcionario.nome,
        data: data,
        itens: calc.itens));
    registradas++;
    return !offline;
  }
}

class FakePagamentos extends Fake implements PagamentoRepositorio {
  @override
  Stream<Fluxo<List<Pagamento>>> pagamentos({required int limite, String? funcionarioId}) =>
      Stream.value(const Fluxo([]));
  @override
  Stream<Fluxo<List<Pagamento>>> pagamentosDesde(DateTime inicio) => Stream.value(const Fluxo([]));
}

// ------------------------------------------------------------ dados de exemplo

const manga = Produto(id: 'manga', nome: 'Manga', categoria: 'Fruta de Verdade', precoCentavos: 400, estoque: 20);
const trufado =
    Produto(id: 'trufado', nome: 'Limão Trufado', categoria: 'Trufados', precoCentavos: 650, estoque: 5);
const joao = Funcionario(id: 'f1', nome: 'João Silva', telefone: '11912345678');

Venda vendaExemplo(String id, DateTime data, List<ItemVenda> itens, {String funcionarioId = 'f1'}) =>
    Venda(id: id, funcionarioId: funcionarioId, funcionarioNome: 'João Silva', data: data, itens: itens);

ObservabilidadeNula obsNula() => ObservabilidadeNula();
