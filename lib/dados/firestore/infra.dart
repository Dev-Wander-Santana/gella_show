import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../dominio/erros.dart';
import '../../dominio/modelos.dart';

typedef Doc = DocumentSnapshot<Map<String, dynamic>>;
typedef Ref = DocumentReference<Map<String, dynamic>>;

// ------------------------------------------------------------- CONVERSORES

DateTime _data(dynamic v) => v is Timestamp ? v.toDate() : DateTime.now();
DateTime? _dataOuNull(dynamic v) => v is Timestamp ? v.toDate() : null;
int _int(dynamic v) => (v as num?)?.toInt() ?? 0;
String _txt(dynamic v) => (v as String?) ?? '';
Map<String, dynamic> _mapa(dynamic e) => Map<String, dynamic>.from(e as Map);

Produto produtoDe(Doc d) {
  final m = d.data() ?? const {};
  return Produto(
    id: d.id,
    nome: _txt(m['nome']),
    categoria: _txt(m['categoria']),
    precoCentavos: _int(m['precoCentavos']),
    estoque: _int(m['estoque']),
    ativo: (m['ativo'] as bool?) ?? true,
    ordem: _int(m['ordem']),
  );
}

Funcionario funcionarioDe(Doc d) {
  final m = d.data() ?? const {};
  return Funcionario(
    id: d.id,
    nome: _txt(m['nome']),
    telefone: _txt(m['telefone']),
    email: _txt(m['email']),
    compradoCentavos: _int(m['compradoCentavos']),
    pagoCentavos: _int(m['pagoCentavos']),
    saldoCentavos: _int(m['saldoCentavos']),
    unidadesPendentes: _int(m['unidadesPendentes']),
    ativo: (m['ativo'] as bool?) ?? true,
  );
}

ItemVenda _itemVendaDe(Map<String, dynamic> m) => ItemVenda(
      produtoId: _txt(m['produtoId']),
      nome: _txt(m['nome']),
      precoCentavos: _int(m['precoCentavos']),
      qtd: _int(m['qtd']),
      qtdPaga: _int(m['qtdPaga']),
    );

Map<String, dynamic> itemVendaParaMapa(ItemVenda i) => {
      'produtoId': i.produtoId,
      'nome': i.nome,
      'precoCentavos': i.precoCentavos,
      'qtd': i.qtd,
      'qtdPaga': i.qtdPaga,
    };

Venda vendaDe(Doc d) {
  final m = d.data() ?? const {};
  return Venda(
    id: d.id,
    funcionarioId: _txt(m['funcionarioId']),
    funcionarioNome: _txt(m['funcionarioNome']),
    data: _data(m['data']),
    itens: ((m['itens'] as List?) ?? const []).map((e) => _itemVendaDe(_mapa(e))).toList(),
  );
}

ItemPagamento _itemPagamentoDe(Map<String, dynamic> m) => ItemPagamento(
      vendaId: _txt(m['vendaId']),
      indice: _int(m['indice']),
      produtoId: _txt(m['produtoId']),
      nome: _txt(m['nome']),
      precoCentavos: _int(m['precoCentavos']),
      qtd: _int(m['qtd']),
    );

Map<String, dynamic> itemPagamentoParaMapa(ItemPagamento i) => {
      'vendaId': i.vendaId,
      'indice': i.indice,
      'produtoId': i.produtoId,
      'nome': i.nome,
      'precoCentavos': i.precoCentavos,
      'qtd': i.qtd,
    };

Pagamento pagamentoDe(Doc d) {
  final m = d.data() ?? const {};
  return Pagamento(
    id: d.id,
    funcionarioId: _txt(m['funcionarioId']),
    funcionarioNome: _txt(m['funcionarioNome']),
    data: _data(m['data']),
    obs: _txt(m['obs']),
    itens: ((m['itens'] as List?) ?? const []).map((e) => _itemPagamentoDe(_mapa(e))).toList(),
  );
}

Movimentacao movimentacaoDe(Doc d) {
  final m = d.data() ?? const {};
  return Movimentacao(
    id: d.id,
    produtoNome: _txt(m['produtoNome']),
    tipo: _txt(m['tipo']),
    qtd: _int(m['qtd']),
    data: _data(m['data']),
    obs: _txt(m['obs']),
  );
}

Atividade atividadeDe(Doc d) {
  final m = d.data() ?? const {};
  return Atividade(
    id: d.id,
    uid: _txt(m['uid']),
    acao: _txt(m['acao']),
    entidade: _txt(m['entidade']),
    entidadeId: _txt(m['entidadeId']),
    detalhe: _txt(m['detalhe']),
    data: _dataOuNull(m['data']),
  );
}

Consentimento consentimentoDe(Map<String, dynamic> m) => Consentimento(
      analytics: (m['analytics'] as bool?) ?? false,
      crashlytics: (m['crashlytics'] as bool?) ?? false,
      versaoPolitica: _txt(m['versaoPolitica']),
      aceitoEm: _dataOuNull(m['aceitoEm']),
      atualizadoEm: _dataOuNull(m['atualizadoEm']),
    );

// ------------------------------------------------------- TRADUÇÃO DE ERROS

/// Converte erros do Firebase em [ErroNegocio] com mensagem em português,
/// para a interface não precisar conhecer o SDK.
Object traduzirErro(Object e) {
  if (e is ErroNegocio) return e;
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-email':
        return const ErroNegocio('Dados de acesso inválidos.');
      case 'too-many-requests':
        return const ErroNegocio('Muitas tentativas. Espere alguns minutos e tente de novo.');
      case 'network-request-failed':
        return const ErroNegocio('Sem internet. Verifique a conexão.');
      case 'email-already-in-use':
        return const ErroNegocio('Esse acesso já existe.');
      case 'popup-closed-by-user':
      case 'web-context-canceled':
      case 'canceled':
        return const ErroNegocio('Login cancelado.');
      case 'account-exists-with-different-credential':
        return const ErroNegocio('Já existe uma conta com esse e-mail. Entre com e-mail e senha.');
      case 'requires-recent-login':
        return const ErroNegocio('Por segurança, saia e entre de novo antes de continuar.');
      default:
        return ErroNegocio('Erro de acesso: ${e.message ?? e.code}');
    }
  }
  if (e is FirebaseException) {
    switch (e.code) {
      case 'permission-denied':
        return const ErroNegocio('Sem permissão para essa ação.');
      case 'unavailable':
        return const ErroNegocio('Sem conexão com o servidor. Tente de novo em instantes.');
      case 'failed-precondition':
        return ErroNegocio('Configuração pendente no servidor (índice): ${e.message ?? ''}');
      default:
        return ErroNegocio('Erro no servidor: ${e.message ?? e.code}');
    }
  }
  if (e is TimeoutException) {
    return const ErroNegocio('O servidor demorou para responder. Verifique a internet e tente de novo.');
  }
  return e;
}

/// Executa [f] traduzindo qualquer erro com [traduzirErro].
Future<T> traduzir<T>(Future<T> Function() f) async {
  try {
    return await f();
  } catch (e, s) {
    final t = traduzirErro(e);
    if (identical(t, e)) rethrow;
    Error.throwWithStackTrace(t, s);
  }
}

StreamTransformer<T, T> _traduzirStream<T>() => StreamTransformer<T, T>.fromHandlers(
    handleError: (e, s, sink) => sink.addError(traduzirErro(e), s));

// ------------------------------------------------------------ FLUXOS

/// Lista em tempo real com informação de cache e de escrita pendente.
Stream<Fluxo<List<T>>> fluxoLista<T>(Query<Map<String, dynamic>> q, T Function(Doc) conv) =>
    q.snapshots(includeMetadataChanges: true).map((s) => Fluxo(
          s.docs.map(conv).toList(),
          doCache: s.metadata.isFromCache,
          pendente: s.metadata.hasPendingWrites,
        )).transform(_traduzirStream());

Stream<Fluxo<T?>> fluxoDoc<T>(Ref ref, T Function(Doc) conv) =>
    ref.snapshots(includeMetadataChanges: true).map((d) => Fluxo(
          d.exists ? conv(d) : null,
          doCache: d.metadata.isFromCache,
          pendente: d.metadata.hasPendingWrites,
        )).transform(_traduzirStream());

// ----------------------------------------------------- RETENTATIVA

bool _transitorio(Object e) =>
    e is TimeoutException ||
    (e is FirebaseException &&
        const {'unavailable', 'deadline-exceeded', 'resource-exhausted', 'aborted'}.contains(e.code));

final _aleatorio = Random();

/// Executa [operacao] com tempo limite e até [tentativas] tentativas,
/// esperando cada vez mais entre elas (backoff exponencial com jitter).
Future<T> comRetentativa<T>(Future<T> Function() operacao,
    {int tentativas = 3,
    Duration limite = const Duration(seconds: 10),
    Duration base = const Duration(milliseconds: 400)}) async {
  for (var n = 1;; n++) {
    try {
      return await operacao().timeout(limite);
    } catch (e) {
      if (n >= tentativas || !_transitorio(e)) {
        final t = traduzirErro(e);
        if (identical(t, e)) rethrow;
        throw t;
      }
      final espera = base.inMilliseconds * pow(2, n - 1);
      final jitter = _aleatorio.nextInt(base.inMilliseconds);
      await Future<void>.delayed(Duration(milliseconds: espera.toInt() + jitter));
    }
  }
}

// ----------------------------------------- OPERAÇÃO ATÔMICA / OFFLINE

/// Leituras e gravações de uma operação com vários documentos.
abstract class OperacaoAtomica {
  Future<Doc> ler(Ref ref);
  void criar(Ref ref, Map<String, dynamic> dados);
  void atualizar(Ref ref, Map<String, dynamic> dados);
  void excluir(Ref ref);
}

class _OpTransacao implements OperacaoAtomica {
  final Transaction tx;
  _OpTransacao(this.tx);
  @override
  Future<Doc> ler(Ref ref) => tx.get(ref);
  @override
  void criar(Ref ref, Map<String, dynamic> dados) => tx.set(ref, dados);
  @override
  void atualizar(Ref ref, Map<String, dynamic> dados) => tx.update(ref, dados);
  @override
  void excluir(Ref ref) => tx.delete(ref);
}

class _OpLote implements OperacaoAtomica {
  final WriteBatch lote;
  _OpLote(this.lote);
  @override
  Future<Doc> ler(Ref ref) => ref.get(); // sem conexão, lê do cache do aparelho
  @override
  void criar(Ref ref, Map<String, dynamic> dados) => lote.set(ref, dados);
  @override
  void atualizar(Ref ref, Map<String, dynamic> dados) => lote.update(ref, dados);
  @override
  void excluir(Ref ref) => lote.delete(ref);
}

/// Com internet: TRANSAÇÃO (lê e grava de forma consistente).
/// Sem internet: LOTE atômico montado com os dados do cache; o Firestore
/// guarda no aparelho e envia sozinho quando a conexão voltar.
/// Como só existe um administrador gravando, não há concorrência entre
/// escritores, e os contadores usam incrementos (comutativos).
class ExecutorAtomico {
  final FirebaseFirestore db;
  final void Function(Object erro, StackTrace pilha)? aoFalharEnvio;
  ExecutorAtomico(this.db, {this.aoFalharEnvio});

  /// Devolve true se o servidor confirmou; false se ficou pendente.
  Future<bool> executar(Future<void> Function(OperacaoAtomica op) corpo) =>
      traduzir(() => _executar(corpo));

  Future<bool> _executar(Future<void> Function(OperacaoAtomica op) corpo) async {
    try {
      await db.runTransaction((tx) => corpo(_OpTransacao(tx)),
          timeout: const Duration(seconds: 8));
      return true;
    } on FirebaseException catch (e) {
      if (!_transitorio(e)) rethrow;
    } on TimeoutException {
      // sem resposta do servidor: segue para o modo offline
    }
    final lote = db.batch();
    await corpo(_OpLote(lote));
    final envio = lote.commit();
    try {
      await envio.timeout(const Duration(seconds: 3));
      return true;
    } on TimeoutException {
      envio.catchError((Object e, StackTrace s) => aoFalharEnvio?.call(e, s));
      return false;
    }
  }
}

// ------------------------------------------------------------- BASE

/// Base das implementações: coleções e registro de atividades.
abstract class FirestoreBase {
  final FirebaseFirestore db;
  final FirebaseAuth auth;
  final ExecutorAtomico executor;

  FirestoreBase(this.db, this.auth, this.executor);

  CollectionReference<Map<String, dynamic>> get produtosCol => db.collection('produtos');
  CollectionReference<Map<String, dynamic>> get funcionariosCol => db.collection('funcionarios');
  CollectionReference<Map<String, dynamic>> get vendasCol => db.collection('vendas');
  CollectionReference<Map<String, dynamic>> get pagamentosCol => db.collection('pagamentos');
  CollectionReference<Map<String, dynamic>> get movsCol => db.collection('movimentacoes_estoque');
  CollectionReference<Map<String, dynamic>> get atividadesCol => db.collection('atividades');
  CollectionReference<Map<String, dynamic>> get acessosCol => db.collection('acessos');

  /// Grava o registro de atividade DENTRO da mesma operação atômica.
  void registrarAtividade(OperacaoAtomica op, String acao, String entidade,
      {String entidadeId = '', String detalhe = ''}) {
    final uid = auth.currentUser?.uid;
    if (uid == null) return;
    op.criar(atividadesCol.doc(), mapaAtividade(uid, acao, entidade, entidadeId, detalhe));
  }

  static Map<String, dynamic> mapaAtividade(
          String uid, String acao, String entidade, String entidadeId, String detalhe) =>
      {
        'uid': uid,
        'acao': acao,
        'entidade': entidade,
        'entidadeId': entidadeId,
        'detalhe': detalhe.length > 300 ? detalhe.substring(0, 300) : detalhe,
        'data': FieldValue.serverTimestamp(),
      };

  Map<String, dynamic> mov(String produtoId, String nome, String tipo, int qtd, DateTime data,
          String obs, [String? ref]) =>
      {
        'produtoId': produtoId,
        'produtoNome': nome,
        'tipo': tipo,
        'qtd': qtd,
        'data': Timestamp.fromDate(data),
        'obs': obs,
        'ref': ref ?? '',
        'criadoEm': FieldValue.serverTimestamp(),
      };
}
