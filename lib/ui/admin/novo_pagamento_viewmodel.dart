import 'dart:async';

import '../../dados/repositorios.dart';
import '../../dados/servicos/observabilidade.dart';
import '../../dominio/modelos.dart';
import '../comum/formato.dart';
import '../comum/view_model.dart';

/// Registra ou edita um pagamento por unidade.
class NovoPagamentoViewModel extends ViewModelBase with ExecutaAcoes {
  final PagamentoRepositorio repo;
  final FuncionarioRepositorio funcionariosRepo;
  final ObservabilidadeServico obs;
  final Pagamento? editar;

  NovoPagamentoViewModel(this.repo, this.funcionariosRepo, this.obs, {this.editar, String? funcionarioId}) {
    final p = editar;
    if (p != null) {
      this.funcionarioId = p.funcionarioId;
      data = p.data;
      obs0 = p.obs;
      qtds.addAll(p.qtdPorChave);
    } else {
      this.funcionarioId = funcionarioId;
    }
  }

  String? funcionarioId;
  DateTime data = DateTime.now();
  String obs0 = '';
  final Map<String, int> qtds = {};
  List<Funcionario>? funcionarios;
  List<GrupoPendente>? grupos;
  bool carregandoGrupos = false;
  Object? erro;
  StreamSubscription<Object?>? _sub;

  bool get editando => editar != null;

  EstadoTela get estado {
    if (erro != null && funcionarios == null) return EstadoTela.erro;
    if (funcionarios == null) return EstadoTela.carregando;
    return EstadoTela.sucesso;
  }

  String get mensagemErro => erro == null ? '' : mensagemDeErro(erro!);

  void iniciar() {
    _sub = funcionariosRepo.funcionarios().listen((f) {
      funcionarios = f.dados;
      notificar();
    }, onError: (Object e) {
      erro = e;
      notificar();
    });
    if (funcionarioId != null) carregarPendencias();
  }

  List<Funcionario> get opcoes => (funcionarios ?? const [])
      .where((f) => f.ativo || f.saldoCentavos > 0 || f.id == funcionarioId)
      .toList();

  Future<void> carregarPendencias() async {
    final id = funcionarioId;
    if (id == null) return;
    carregandoGrupos = true;
    grupos = null;
    erro = null;
    notificar();
    try {
      final g = await repo.gruposPendentes(id, somandoPagamento: editar);
      if (id == funcionarioId) grupos = g;
    } catch (e) {
      erro = e;
    } finally {
      carregandoGrupos = false;
      notificar();
    }
  }

  void escolherFuncionario(String? id) {
    funcionarioId = id;
    qtds.clear();
    notificar();
    carregarPendencias();
  }

  void mudarData(DateTime d) {
    data = d;
    notificar();
  }

  void mudarQtd(GrupoPendente g, int n) {
    qtds[g.chave] = n.clamp(0, g.qtd);
    notificar();
  }

  void pagarTudo() {
    for (final g in grupos ?? const <GrupoPendente>[]) {
      qtds[g.chave] = g.qtd;
    }
    notificar();
  }

  void limpar() {
    qtds.clear();
    notificar();
  }

  int qtd(GrupoPendente g) => qtds[g.chave] ?? 0;
  int get unidades => qtds.values.fold(0, (s, q) => s + q);
  int get total => (grupos ?? const <GrupoPendente>[]).fold(0, (t, g) => t + qtd(g) * g.precoCentavos);
  bool get podeSalvar => !ocupado && funcionarioId != null && unidades > 0;

  Future<Resultado> salvar(String observacao) {
    final id = funcionarioId;
    if (id == null) return Future.value(const Resultado.erro('Escolha o funcionário.'));
    if (editando) {
      return acao(() => obs.medir('editar_pagamento', () => repo.editar(editar!, qtds, data, observacao)),
          sucesso: 'Pagamento atualizado');
    }
    final f = (funcionarios ?? const <Funcionario>[]).where((f) => f.id == id).firstOrNull;
    if (f == null) return Future.value(const Resultado.erro('Funcionário não encontrado.'));
    return acao(() async {
      final enviado = await obs.medir(
          'registrar_pagamento',
          () => repo.registrar(
              funcionarioId: f.id, funcionarioNome: f.nome, qtdPorChave: qtds, data: data, obs: observacao));
      await obs.evento('pagamento_registrado', {'unidades': unidades, 'valor_centavos': total});
      return enviado;
    }, sucesso: 'Pagamento registrado');
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
