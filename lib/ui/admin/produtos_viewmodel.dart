import 'dart:async';

import '../../dados/repositorios.dart';
import '../../dominio/modelos.dart';
import '../../dominio/regras/indicadores.dart';
import '../comum/formato.dart';
import '../comum/view_model.dart';

class ProdutosViewModel extends ViewModelBase with ExecutaAcoes {
  final ProdutoRepositorio repo;
  ProdutosViewModel(this.repo);

  StreamSubscription<Fluxo<List<Produto>>>? _sub;
  List<Produto> produtos = const [];
  bool carregando = true;
  bool doCache = false;
  bool pendente = false;
  Object? erro;

  void iniciar() {
    _sub?.cancel();
    _sub = repo.produtos().listen((f) {
      produtos = f.dados;
      doCache = f.doCache;
      pendente = f.pendente;
      carregando = false;
      erro = null;
      notificar();
    }, onError: (Object e) {
      erro = e;
      carregando = false;
      notificar();
    });
  }

  EstadoTela get estado {
    if (erro != null && produtos.isEmpty) return EstadoTela.erro;
    if (carregando) return EstadoTela.carregando;
    return produtos.isEmpty ? EstadoTela.vazio : EstadoTela.sucesso;
  }

  String get mensagemErro => erro == null ? '' : mensagemDeErro(erro!);

  Map<String, List<Produto>> get porCategoria {
    final m = <String, List<Produto>>{};
    for (final p in produtos) {
      m.putIfAbsent(p.categoria, () => []).add(p);
    }
    return m;
  }

  int get estoqueTotal => produtos.where((p) => p.ativo).fold(0, (t, p) => t + p.estoque);
  bool estoqueBaixo(Produto p) => p.ativo && p.estoque <= limiteEstoqueBaixo;

  Future<Resultado> salvar({Produto? existente, required String nome, required String categoria, required int preco}) =>
      acao(() => repo.salvar(existente: existente, nome: nome, categoria: categoria, precoCentavos: preco),
          sucesso: 'Produto salvo');

  Future<Resultado> entrada(Produto p, int qtd, String obs) =>
      acao(() => repo.entradaEstoque(p, qtd, obs), sucesso: '+$qtd ${p.nome}');

  Future<Resultado> ajustar(Produto p, int novo, String obs) =>
      acao(() => repo.ajustarEstoque(p, novo, obs), sucesso: 'Estoque ajustado');

  Future<Resultado> alternarAtivo(Produto p) =>
      acao(() => repo.alterarAtivo(p, !p.ativo), sucesso: p.ativo ? 'Produto desativado' : 'Produto reativado');

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

class MovimentacoesViewModel extends ListaPaginadaViewModel<Movimentacao> {
  final ProdutoRepositorio repo;
  MovimentacoesViewModel(this.repo);
  @override
  Stream<Fluxo<List<Movimentacao>>> fonte(int limite) => repo.movimentacoes(limite: limite);
}

class AtividadesViewModel extends ListaPaginadaViewModel<Atividade> {
  final AtividadeRepositorio repo;
  final FuncionarioRepositorio funcionarios;
  AtividadesViewModel(this.repo, this.funcionarios);

  Map<String, String> _nomes = const {};
  StreamSubscription<Object?>? _subNomes;

  @override
  Stream<Fluxo<List<Atividade>>> fonte(int limite) => repo.atividades(limite: limite);

  @override
  void iniciar() {
    _subNomes ??= funcionarios.funcionarios().listen((f) {
      _nomes = {for (final x in f.dados) x.id: x.nome};
      notificar();
    }, onError: (_) {});
    super.iniciar();
  }

  /// Nome de quem fez a ação (funcionário) ou "Administrador".
  String quem(Atividade a) => _nomes[a.uid] ?? 'Administrador';

  static String descreverAcao(String acao) => switch (acao) {
        'login' => 'Entrou no app',
        'logout' => 'Saiu do app',
        'criar' => 'Cadastrou',
        'editar' => 'Editou',
        'desativar' => 'Desativou',
        'reativar' => 'Reativou',
        'entrada_estoque' => 'Entrada no estoque',
        'ajuste_estoque' => 'Ajuste de estoque',
        'registrar_venda' => 'Registrou venda',
        'editar_venda' => 'Editou venda',
        'excluir_venda' => 'Excluiu venda',
        'registrar_pagamento' => 'Registrou pagamento',
        'excluir_pagamento' => 'Excluiu pagamento',
        'consentimento' => 'Alterou consentimento',
        'excluir_conta' => 'Excluiu a própria conta',
        'cadastro_inicial' => 'Cadastro inicial',
        _ => acao,
      };

  @override
  void dispose() {
    _subNomes?.cancel();
    super.dispose();
  }
}
