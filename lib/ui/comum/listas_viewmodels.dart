import 'dart:async';

import '../../dados/repositorios.dart';
import '../../dados/servicos/observabilidade.dart';
import '../../dominio/modelos.dart';
import 'formato.dart';
import 'view_model.dart';

/// Vendas (todas ou de um funcionário), com paginação e ações do admin.
class VendasListaViewModel extends ListaPaginadaViewModel<Venda> {
  final VendaRepositorio repo;
  final ObservabilidadeServico obs;
  String? funcionarioId;
  VendasListaViewModel(this.repo, this.obs, {this.funcionarioId});

  @override
  Stream<Fluxo<List<Venda>>> fonte(int limite) => repo.vendas(limite: limite, funcionarioId: funcionarioId);

  void filtrar(String? id) {
    if (id == funcionarioId) return;
    funcionarioId = id;
    reiniciar();
  }

  Future<Resultado> excluir(Venda v) =>
      acao(() => obs.medir('excluir_venda', () => repo.excluir(v)), sucesso: 'Venda excluída');
}

/// Pagamentos (todos ou de um funcionário), com paginação e ações do admin.
class PagamentosListaViewModel extends ListaPaginadaViewModel<Pagamento> {
  final PagamentoRepositorio repo;
  final ObservabilidadeServico obs;
  String? funcionarioId;
  PagamentosListaViewModel(this.repo, this.obs, {this.funcionarioId});

  @override
  Stream<Fluxo<List<Pagamento>>> fonte(int limite) =>
      repo.pagamentos(limite: limite, funcionarioId: funcionarioId);

  void filtrar(String? id) {
    if (id == funcionarioId) return;
    funcionarioId = id;
    reiniciar();
  }

  Future<Resultado> excluir(Pagamento p) =>
      acao(() => obs.medir('excluir_pagamento', () => repo.excluir(p)), sucesso: 'Pagamento excluído');
}

/// O que o funcionário ainda deve, agrupado por produto e preço.
class PendenciasViewModel extends ViewModelBase {
  final VendaRepositorio repo;
  final String funcionarioId;
  PendenciasViewModel(this.repo, this.funcionarioId);

  StreamSubscription<Fluxo<List<Venda>>>? _sub;
  List<GrupoPendente> grupos = const [];
  bool carregando = true;
  Object? erro;

  int get totalCentavos => grupos.fold(0, (t, g) => t + g.totalCentavos);

  EstadoTela get estado {
    if (erro != null && grupos.isEmpty) return EstadoTela.erro;
    if (carregando) return EstadoTela.carregando;
    return grupos.isEmpty ? EstadoTela.vazio : EstadoTela.sucesso;
  }

  String get mensagemErro => erro == null ? '' : mensagemDeErro(erro!);

  void iniciar() {
    _sub?.cancel();
    _sub = repo.vendasEmAbertoAoVivo(funcionarioId).listen((f) {
      grupos = agruparPendencias(f.dados);
      carregando = false;
      erro = null;
      notificar();
    }, onError: (Object e) {
      erro = e;
      carregando = false;
      notificar();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// Um funcionário em tempo real (cartões de resumo, detalhe do admin).
class FuncionarioViewModel extends ViewModelBase with ExecutaAcoes {
  final FuncionarioRepositorio repo;
  final String id;
  FuncionarioViewModel(this.repo, this.id);

  StreamSubscription<Fluxo<Funcionario?>>? _sub;
  Funcionario? funcionario;
  bool carregando = true;
  bool doCache = false;
  bool pendente = false;
  Object? erro;

  EstadoTela get estado {
    if (erro != null && funcionario == null) return EstadoTela.erro;
    if (carregando) return EstadoTela.carregando;
    return funcionario == null ? EstadoTela.vazio : EstadoTela.sucesso;
  }

  String get mensagemErro => erro == null ? '' : mensagemDeErro(erro!);

  void iniciar() {
    _sub?.cancel();
    _sub = repo.funcionario(id).listen((f) {
      funcionario = f.dados;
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

  Future<Resultado> alterarAtivo() {
    final f = funcionario!;
    return acao(() => repo.alterarAtivo(f, !f.ativo),
        sucesso: f.ativo ? 'Funcionário desativado' : 'Funcionário reativado');
  }

  Future<Resultado> editar(String nome, String telefone) => acao(() async {
        await repo.editar(funcionario!, nome: nome, telefone: telefone);
        return true;
      }, sucesso: 'Funcionário salvo');

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
