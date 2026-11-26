import 'dart:async';

import '../../dados/repositorios.dart';
import '../../dados/servicos/observabilidade.dart';
import '../../dominio/modelos.dart';
import '../comum/formato.dart';
import '../comum/view_model.dart';

/// Lança ou edita uma venda fiado.
class NovaVendaViewModel extends ViewModelBase with ExecutaAcoes {
  final VendaRepositorio vendas;
  final ProdutoRepositorio produtosRepo;
  final FuncionarioRepositorio funcionariosRepo;
  final ObservabilidadeServico obs;
  final Venda? editar;

  NovaVendaViewModel(this.vendas, this.produtosRepo, this.funcionariosRepo, this.obs,
      {this.editar, String? funcionarioId}) {
    final v = editar;
    if (v != null) {
      funcionarioId = v.funcionarioId;
      data = v.data;
      for (final i in v.itens) {
        qtds[i.produtoId] = (qtds[i.produtoId] ?? 0) + i.qtd;
        _antigos[i.produtoId] = (_antigos[i.produtoId] ?? 0) + i.qtd;
        _precoAntigo[i.produtoId] = i.precoCentavos;
      }
    }
    this.funcionarioId = funcionarioId;
  }

  String? funcionarioId;
  DateTime data = DateTime.now();
  final Map<String, int> qtds = {};
  final Map<String, int> _antigos = {};
  final Map<String, int> _precoAntigo = {};

  List<Funcionario>? funcionarios;
  List<Produto>? produtos;
  Object? erro;
  final _subs = <StreamSubscription<Object?>>[];

  bool get editando => editar != null;

  EstadoTela get estado {
    if (erro != null) return EstadoTela.erro;
    if (funcionarios == null || produtos == null) return EstadoTela.carregando;
    return EstadoTela.sucesso;
  }

  String get mensagemErro => erro == null ? '' : mensagemDeErro(erro!);

  void iniciar() {
    _subs.add(funcionariosRepo.funcionarios().listen((f) {
      funcionarios = f.dados;
      notificar();
    }, onError: _aoErro));
    _subs.add(produtosRepo.produtos().listen((f) {
      produtos = f.dados;
      notificar();
    }, onError: _aoErro));
  }

  void _aoErro(Object e) {
    erro = e;
    notificar();
  }

  /// Funcionários que podem aparecer na escolha (ativos, ou o da edição).
  List<Funcionario> get opcoes =>
      (funcionarios ?? const []).where((f) => f.ativo || f.id == funcionarioId).toList();

  /// Produtos ativos, mais os que já estão na venda editada.
  Map<String, List<Produto>> get porCategoria {
    final m = <String, List<Produto>>{};
    for (final p in produtos ?? const <Produto>[]) {
      if (p.ativo || (qtds[p.id] ?? 0) > 0) m.putIfAbsent(p.categoria, () => []).add(p);
    }
    return m;
  }

  int preco(Produto p) => _precoAntigo[p.id] ?? p.precoCentavos;
  int disponivel(Produto p) => p.estoque + (_antigos[p.id] ?? 0);
  int qtd(Produto p) => qtds[p.id] ?? 0;

  int get unidades => qtds.values.fold(0, (s, q) => s + q);
  int get total {
    var t = 0;
    for (final p in produtos ?? const <Produto>[]) {
      t += qtd(p) * preco(p);
    }
    return t;
  }

  bool get podeSalvar => !ocupado && funcionarioId != null && unidades > 0;

  void escolherFuncionario(String? id) {
    funcionarioId = id;
    notificar();
  }

  void mudarData(DateTime d) {
    data = d;
    notificar();
  }

  void mudarQtd(Produto p, int n) {
    qtds[p.id] = n.clamp(0, disponivel(p));
    notificar();
  }

  Future<Resultado> salvar() {
    final id = funcionarioId;
    if (id == null) return Future.value(const Resultado.erro('Escolha o funcionário.'));
    if (editando) {
      return acao(() => obs.medir('editar_venda', () => vendas.editar(editar!, qtds, data)),
          sucesso: 'Venda atualizada');
    }
    final f = (funcionarios ?? const <Funcionario>[]).where((f) => f.id == id).firstOrNull;
    if (f == null) return Future.value(const Resultado.erro('Funcionário não encontrado.'));
    return acao(() async {
      final enviado = await obs.medir(
          'registrar_venda', () => vendas.registrar(funcionario: f, qtdPorProduto: qtds, data: data));
      await obs.evento('venda_registrada', {'unidades': unidades, 'valor_centavos': total});
      return enviado;
    }, sucesso: 'Venda lançada');
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }
}
