import 'dart:async';

import '../../dados/repositorios.dart';
import '../../dominio/modelos.dart';
import '../comum/formato.dart';
import '../comum/view_model.dart';

/// Lista de funcionários (aba Funcionários, filtros e seleção em formulários).
class FuncionariosViewModel extends ViewModelBase with ExecutaAcoes {
  final FuncionarioRepositorio repo;
  FuncionariosViewModel(this.repo);

  StreamSubscription<Fluxo<List<Funcionario>>>? _sub;
  List<Funcionario> todos = const [];
  bool carregando = true;
  bool doCache = false;
  bool pendente = false;
  Object? erro;
  String busca = '';
  bool mostrarInativos = false;

  void iniciar() {
    _sub?.cancel();
    _sub = repo.funcionarios().listen((f) {
      todos = f.dados;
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

  List<Funcionario> get ativos => todos.where((f) => f.ativo).toList();

  List<Funcionario> get filtrados {
    final b = busca.toLowerCase();
    return todos
        .where((f) => mostrarInativos || f.ativo)
        .where((f) => b.isEmpty || f.nome.toLowerCase().contains(b) || f.telefone.contains(b))
        .toList();
  }

  int get totalAReceber => todos.fold(0, (t, f) => t + f.saldoCentavos);

  EstadoTela get estado {
    if (erro != null && todos.isEmpty) return EstadoTela.erro;
    if (carregando) return EstadoTela.carregando;
    return filtrados.isEmpty ? EstadoTela.vazio : EstadoTela.sucesso;
  }

  String get mensagemErro => erro == null ? '' : mensagemDeErro(erro!);

  void buscar(String texto) {
    busca = texto;
    notificar();
  }

  void alternarInativos(bool v) {
    mostrarInativos = v;
    notificar();
  }

  Future<Resultado> criar(String nome, String telefone) => acao(() async {
        await repo.criar(nome: nome, telefone: telefone);
        return true;
      }, sucesso: 'Funcionário cadastrado');

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
