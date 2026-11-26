import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../dominio/modelos.dart';
import 'formato.dart';

/// Os quatro estados que toda tela que mostra dados precisa tratar.
enum EstadoTela { carregando, vazio, erro, sucesso }

/// Base das ViewModels: não conhece widgets; só avisa a View que mudou.
abstract class ViewModelBase extends ChangeNotifier {
  bool _descartado = false;
  bool get descartado => _descartado;

  void notificar() {
    if (!_descartado) notifyListeners();
  }

  @override
  void dispose() {
    _descartado = true;
    super.dispose();
  }
}

/// Resultado de uma ação (salvar, excluir...) para a View mostrar.
class Resultado {
  final bool ok;
  final String mensagem;
  const Resultado.ok(this.mensagem) : ok = true;
  const Resultado.erro(this.mensagem) : ok = false;
}

mixin ExecutaAcoes on ViewModelBase {
  bool ocupado = false;

  /// Executa uma escrita. [f] devolve false quando ficou pendente (offline).
  Future<Resultado> acao(Future<bool?> Function() f, {required String sucesso}) async {
    if (ocupado) return const Resultado.erro('Aguarde a operação anterior terminar.');
    ocupado = true;
    notificar();
    try {
      final enviado = await f();
      return Resultado.ok(enviado == false
          ? '$sucesso. Sem internet: será enviado quando a conexão voltar.'
          : sucesso);
    } catch (e) {
      return Resultado.erro(mensagemDeErro(e));
    } finally {
      ocupado = false;
      notificar();
    }
  }
}

/// Lista em tempo real com paginação ("carregar mais"), estado de
/// carregamento/vazio/erro, indicação de cache e cancelamento do listener.
abstract class ListaPaginadaViewModel<T> extends ViewModelBase with ExecutaAcoes {
  static const tamanhoPagina = 30;

  Stream<Fluxo<List<T>>> fonte(int limite);

  StreamSubscription<Fluxo<List<T>>>? _sub;
  int _limite = tamanhoPagina;
  List<T> itens = const [];
  Object? erro;
  bool carregando = true;
  bool carregandoMais = false;
  bool doCache = false;
  bool pendente = false;

  bool get temMais => itens.length >= _limite;

  EstadoTela get estado {
    if (erro != null && itens.isEmpty) return EstadoTela.erro;
    if (carregando) return EstadoTela.carregando;
    if (itens.isEmpty) return EstadoTela.vazio;
    return EstadoTela.sucesso;
  }

  String get mensagemErro => erro == null ? '' : mensagemDeErro(erro!);

  void iniciar() {
    _sub?.cancel();
    _sub = fonte(_limite).listen((f) {
      itens = f.dados;
      doCache = f.doCache;
      pendente = f.pendente;
      erro = null;
      carregando = false;
      carregandoMais = false;
      notificar();
    }, onError: (Object e) {
      erro = e;
      carregando = false;
      carregandoMais = false;
      notificar();
    });
  }

  void carregarMais() {
    if (!temMais || carregandoMais) return;
    carregandoMais = true;
    _limite += tamanhoPagina;
    notificar();
    iniciar();
  }

  /// Volta para a primeira página (ex.: ao mudar um filtro).
  void reiniciar() {
    _limite = tamanhoPagina;
    itens = const [];
    carregando = true;
    erro = null;
    notificar();
    iniciar();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
