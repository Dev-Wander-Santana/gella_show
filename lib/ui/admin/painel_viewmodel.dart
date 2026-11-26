import 'dart:async';

import '../../dados/repositorios.dart';
import '../../dados/servicos/observabilidade.dart';
import '../../dominio/modelos.dart';
import '../../dominio/regras/indicadores.dart';
import '../comum/formato.dart';
import '../comum/view_model.dart';

class PainelViewModel extends ViewModelBase {
  final VendaRepositorio vendasRepo;
  final PagamentoRepositorio pagamentosRepo;
  final FuncionarioRepositorio funcionariosRepo;
  final ProdutoRepositorio produtosRepo;
  final ObservabilidadeServico obs;

  PainelViewModel(this.vendasRepo, this.pagamentosRepo, this.funcionariosRepo, this.produtosRepo, this.obs);

  int periodo = 7; // dias; 0 = este mês
  Indicadores? indicadores;
  Object? erro;
  bool doCache = false;

  List<Venda>? _vendas;
  List<Pagamento>? _pags;
  List<Funcionario>? _funcs;
  List<Produto>? _prods;
  final _subs = <StreamSubscription<Object?>>[];
  StreamSubscription<Object?>? _subVendas, _subPags;
  Completer<void>? _primeiraCarga;

  EstadoTela get estado {
    if (erro != null && indicadores == null) return EstadoTela.erro;
    if (indicadores == null) return EstadoTela.carregando;
    return EstadoTela.sucesso;
  }

  String get mensagemErro => erro == null ? '' : mensagemDeErro(erro!);

  void iniciar() {
    _primeiraCarga = Completer<void>();
    // Trace do Performance Monitoring: tempo até o painel ter todos os dados.
    obs.medir('carregar_painel', () => _primeiraCarga!.future);
    _subs.add(funcionariosRepo.funcionarios().listen((f) {
      _funcs = f.dados;
      _recalcular(f.doCache);
    }, onError: _aoErro));
    _subs.add(produtosRepo.produtos().listen((f) {
      _prods = f.dados;
      _recalcular(f.doCache);
    }, onError: _aoErro));
    _assinarPeriodo();
  }

  void mudarPeriodo(int p) {
    if (p == periodo) return;
    periodo = p;
    indicadores = null;
    notificar();
    _assinarPeriodo();
    obs.evento('painel_periodo', {'dias': p});
  }

  void _assinarPeriodo() {
    _subVendas?.cancel();
    _subPags?.cancel();
    _vendas = null;
    _pags = null;
    final inicio = Indicadores.inicioDoPeriodo(periodo, DateTime.now());
    _subVendas = vendasRepo.vendasDesde(inicio).listen((f) {
      _vendas = f.dados;
      _recalcular(f.doCache);
    }, onError: _aoErro);
    _subPags = pagamentosRepo.pagamentosDesde(inicio).listen((f) {
      _pags = f.dados;
      _recalcular(f.doCache);
    }, onError: _aoErro);
  }

  void _aoErro(Object e) {
    erro = e;
    if (!(_primeiraCarga?.isCompleted ?? true)) _primeiraCarga!.complete();
    notificar();
  }

  void _recalcular(bool cache) {
    if (_vendas == null || _pags == null || _funcs == null || _prods == null) return;
    final agora = DateTime.now();
    indicadores = Indicadores.calcular(
      inicio: Indicadores.inicioDoPeriodo(periodo, agora),
      agora: agora,
      vendas: _vendas!,
      pagamentos: _pags!,
      funcionarios: _funcs!,
      produtos: _prods!,
    );
    doCache = cache;
    erro = null;
    if (!(_primeiraCarga?.isCompleted ?? true)) _primeiraCarga!.complete();
    notificar();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _subVendas?.cancel();
    _subPags?.cancel();
    if (!(_primeiraCarga?.isCompleted ?? true)) _primeiraCarga!.complete();
    super.dispose();
  }
}
