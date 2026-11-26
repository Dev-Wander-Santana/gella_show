import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../dominio/erros.dart';
import '../../dominio/modelos.dart';
import '../../dominio/regras/alocacao_pagamento.dart';
import '../../dominio/regras/ciclo_venda.dart';
import '../../dominio/regras/montagem_venda.dart';
import '../../dominio/regras/validacoes.dart';
import '../../firebase_options.dart';
import '../repositorios.dart';
import 'auth_firebase.dart';
import 'infra.dart';

// =================================================================== PRODUTOS

class ProdutoFirestore extends FirestoreBase implements ProdutoRepositorio {
  ProdutoFirestore(super.db, super.auth, super.executor);

  @override
  Stream<Fluxo<List<Produto>>> produtos() => fluxoLista(produtosCol.orderBy('ordem'), produtoDe);

  @override
  Future<void> garantirProdutosIniciais() async {
    final existentes = await comRetentativa(() => produtosCol.limit(1).get());
    if (existentes.docs.isNotEmpty) return;
    const iniciais = [
      ('Limão Trufado', 'Trufados', 650),
      ('Morango Trufado', 'Trufados', 650),
      ('Brownie de Chocolate', 'Cremosos', 600),
      ('Mousse de Maracujá', 'Cremosos', 600),
      ('Gelato de Amendoim', 'Cremosos', 600),
      ('Manga', 'Fruta de Verdade', 400),
      ('Morango', 'Fruta de Verdade', 400),
      ('Cajá', 'Fruta de Verdade', 400),
      ('Uva', 'Fruta de Verdade', 400),
      ('Coco', 'Fruta de Verdade', 400),
      ('Pote de Sorvete', 'Potes', 1200),
    ];
    await executor.executar((op) async {
      for (var i = 0; i < iniciais.length; i++) {
        final (nome, categoria, preco) = iniciais[i];
        op.criar(produtosCol.doc(), {
          'nome': nome,
          'categoria': categoria,
          'precoCentavos': preco,
          'estoque': 0,
          'ativo': true,
          'ordem': i,
          'criadoEm': FieldValue.serverTimestamp(),
        });
      }
      registrarAtividade(op, 'cadastro_inicial', 'produtos', detalhe: '${iniciais.length} produtos');
    });
  }

  @override
  Future<bool> salvar(
      {Produto? existente, required String nome, required String categoria, required int precoCentavos}) {
    Validacoes.exigir(Validacoes.nome(nome));
    if (precoCentavos <= 0) throw const ErroNegocio('Informe um preço válido.');
    final dados = {
      'nome': nome.trim(),
      'categoria': categoria.trim().isEmpty ? 'Outros' : categoria.trim(),
      'precoCentavos': precoCentavos,
    };
    return executor.executar((op) async {
      if (existente == null) {
        final ref = produtosCol.doc();
        op.criar(ref, {
          ...dados,
          'estoque': 0,
          'ativo': true,
          'ordem': DateTime.now().millisecondsSinceEpoch ~/ 1000,
          'criadoEm': FieldValue.serverTimestamp(),
        });
        registrarAtividade(op, 'criar', 'produtos', entidadeId: ref.id, detalhe: nome.trim());
      } else {
        // Mudar o preço não altera vendas antigas: cada venda guarda o preço do dia.
        op.atualizar(produtosCol.doc(existente.id), dados);
        registrarAtividade(op, 'editar', 'produtos',
            entidadeId: existente.id,
            detalhe: '${existente.nome}: ${existente.precoCentavos} -> $precoCentavos centavos');
      }
    });
  }

  @override
  Future<bool> alterarAtivo(Produto p, bool ativo) => executor.executar((op) async {
        op.atualizar(produtosCol.doc(p.id), {'ativo': ativo});
        registrarAtividade(op, ativo ? 'reativar' : 'desativar', 'produtos',
            entidadeId: p.id, detalhe: p.nome);
      });

  @override
  Future<bool> entradaEstoque(Produto p, int qtd, String obs) {
    if (qtd <= 0) throw const ErroNegocio('Informe uma quantidade maior que zero.');
    return executor.executar((op) async {
      op.atualizar(produtosCol.doc(p.id), {'estoque': FieldValue.increment(qtd)});
      op.criar(movsCol.doc(), mov(p.id, p.nome, 'entrada', qtd, DateTime.now(), obs));
      registrarAtividade(op, 'entrada_estoque', 'produtos', entidadeId: p.id, detalhe: '+$qtd ${p.nome}');
    });
  }

  @override
  Future<bool> ajustarEstoque(Produto p, int novoValor, String obs) {
    if (novoValor < 0) throw const ErroNegocio('O estoque não pode ser negativo.');
    return executor.executar((op) async {
      final atual = produtoDe(await op.ler(produtosCol.doc(p.id))).estoque;
      final diff = novoValor - atual;
      if (diff == 0) return;
      op.atualizar(produtosCol.doc(p.id), {'estoque': FieldValue.increment(diff)});
      op.criar(movsCol.doc(), mov(p.id, p.nome, 'ajuste', diff, DateTime.now(), obs));
      registrarAtividade(op, 'ajuste_estoque', 'produtos',
          entidadeId: p.id, detalhe: '${p.nome}: $atual -> $novoValor');
    });
  }

  @override
  Stream<Fluxo<List<Movimentacao>>> movimentacoes({required int limite}) =>
      fluxoLista(movsCol.orderBy('data', descending: true).limit(limite), movimentacaoDe);
}

// =============================================================== FUNCIONÁRIOS

class FuncionarioFirestore extends FirestoreBase implements FuncionarioRepositorio {
  FuncionarioFirestore(super.db, super.auth, super.executor);

  @override
  Stream<Fluxo<List<Funcionario>>> funcionarios() =>
      fluxoLista(funcionariosCol.orderBy('nome'), funcionarioDe);

  @override
  Stream<Fluxo<Funcionario?>> funcionario(String id) => fluxoDoc(funcionariosCol.doc(id), funcionarioDe);

  /// Segunda instância do Firebase usada só para criar/alterar contas de
  /// funcionários sem deslogar o administrador.
  Future<FirebaseAuth> _authSecundario() async {
    FirebaseApp app;
    try {
      app = Firebase.app('secundario');
    } catch (_) {
      app = await Firebase.initializeApp(
          name: 'secundario', options: DefaultFirebaseOptions.currentPlatform);
    }
    return FirebaseAuth.instanceFor(app: app);
  }

  @override
  Future<void> criar({required String nome, required String telefone}) => traduzir(() async {
    Validacoes.exigir(Validacoes.nome(nome));
    Validacoes.exigir(Validacoes.telefone(telefone));
    final tel = Validacoes.soDigitos(telefone);
    if ((await comRetentativa(() => acessosCol.doc(tel).get(const GetOptions(source: Source.server))))
        .exists) {
      throw const ErroNegocio('Já existe um funcionário com esse telefone.');
    }
    final auth2 = await _authSecundario();
    final email = 'f${DateTime.now().millisecondsSinceEpoch}@${AuthFirebase.dominioInterno}';
    final cred = await auth2.createUserWithEmailAndPassword(
        email: email, password: AuthFirebase.senhaDe(tel));
    final uid = cred.user!.uid;
    await auth2.signOut();

    await executor.executar((op) async {
      op.criar(funcionariosCol.doc(uid), {
        'nome': nome.trim(),
        'telefone': tel,
        'email': email,
        'compradoCentavos': 0,
        'pagoCentavos': 0,
        'saldoCentavos': 0,
        'unidadesPendentes': 0,
        'ativo': true,
        'criadoEm': FieldValue.serverTimestamp(),
      });
      op.criar(acessosCol.doc(tel), {'email': email, 'funcionarioId': uid});
      registrarAtividade(op, 'criar', 'funcionarios', entidadeId: uid, detalhe: nome.trim());
    });
  });

  @override
  Future<void> editar(Funcionario f, {required String nome, required String telefone}) => traduzir(() async {
    Validacoes.exigir(Validacoes.nome(nome));
    Validacoes.exigir(Validacoes.telefone(telefone));
    final tel = Validacoes.soDigitos(telefone);
    final trocouTelefone = tel != f.telefone;

    if (trocouTelefone) {
      if ((await acessosCol.doc(tel).get(const GetOptions(source: Source.server))).exists) {
        throw const ErroNegocio('Já existe um funcionário com esse telefone.');
      }
      // Troca a senha interna da conta para combinar com o novo telefone.
      final auth2 = await _authSecundario();
      final cred = await auth2.signInWithEmailAndPassword(
          email: f.email, password: AuthFirebase.senhaDe(f.telefone));
      await cred.user!.updatePassword(AuthFirebase.senhaDe(tel));
      await auth2.signOut();
    }

    // Atualiza também o nome guardado nas vendas e pagamentos.
    final vendas = nome.trim() != f.nome
        ? (await vendasCol.where('funcionarioId', isEqualTo: f.id).get()).docs
        : <QueryDocumentSnapshot<Map<String, dynamic>>>[];
    final pags = nome.trim() != f.nome
        ? (await pagamentosCol.where('funcionarioId', isEqualTo: f.id).get()).docs
        : <QueryDocumentSnapshot<Map<String, dynamic>>>[];

    await executor.executar((op) async {
      if (trocouTelefone) {
        op.excluir(acessosCol.doc(f.telefone));
        if (f.ativo) op.criar(acessosCol.doc(tel), {'email': f.email, 'funcionarioId': f.id});
      }
      op.atualizar(funcionariosCol.doc(f.id), {'nome': nome.trim(), 'telefone': tel});
      for (final d in [...vendas, ...pags].take(450)) {
        op.atualizar(d.reference, {'funcionarioNome': nome.trim()});
      }
      registrarAtividade(op, 'editar', 'funcionarios',
          entidadeId: f.id, detalhe: trocouTelefone ? '${nome.trim()} (telefone alterado)' : nome.trim());
    });
  });

  @override
  Future<bool> alterarAtivo(Funcionario f, bool ativo) => traduzir(() async {
    if (ativo) {
      final ac = await acessosCol.doc(f.telefone).get();
      if (ac.exists && ac.data()?['funcionarioId'] != f.id) {
        throw const ErroNegocio('Outro funcionário está usando esse telefone.');
      }
    }
    return executor.executar((op) async {
      if (ativo) {
        op.criar(acessosCol.doc(f.telefone), {'email': f.email, 'funcionarioId': f.id});
      } else {
        op.excluir(acessosCol.doc(f.telefone));
      }
      op.atualizar(funcionariosCol.doc(f.id), {'ativo': ativo});
      registrarAtividade(op, ativo ? 'reativar' : 'desativar', 'funcionarios',
          entidadeId: f.id, detalhe: f.nome);
    });
  });
}

// ===================================================================== VENDAS

Map<String, dynamic> _dadosVenda(List<ItemVenda> itens) {
  final total = itens.fold<int>(0, (s, i) => s + i.subtotal);
  final pago = itens.fold<int>(0, (s, i) => s + i.pagoCentavos);
  return {
    'itens': itens.map(itemVendaParaMapa).toList(),
    'totalCentavos': total,
    'pagoCentavos': pago,
    'unidades': itens.fold<int>(0, (s, i) => s + i.qtd),
    'quitada': itens.every((i) => i.pendente == 0),
    'status': CicloVenda.statusDe(itens).name,
  };
}

class VendaFirestore extends FirestoreBase implements VendaRepositorio {
  VendaFirestore(super.db, super.auth, super.executor);

  @override
  Stream<Fluxo<List<Venda>>> vendas({required int limite, String? funcionarioId}) {
    Query<Map<String, dynamic>> q = vendasCol;
    if (funcionarioId != null) q = q.where('funcionarioId', isEqualTo: funcionarioId);
    return fluxoLista(q.orderBy('data', descending: true).limit(limite), vendaDe);
  }

  @override
  Stream<Fluxo<List<Venda>>> vendasDesde(DateTime inicio) => fluxoLista(
      vendasCol.where('data', isGreaterThanOrEqualTo: Timestamp.fromDate(inicio)).orderBy('data'),
      vendaDe);

  @override
  Future<List<Venda>> vendasEmAberto(String funcionarioId) async {
    final s = await comRetentativa(() => vendasCol
        .where('funcionarioId', isEqualTo: funcionarioId)
        .where('quitada', isEqualTo: false)
        .get());
    return s.docs.map(vendaDe).toList()..sort((a, b) => a.data.compareTo(b.data));
  }

  @override
  Stream<Fluxo<List<Venda>>> vendasEmAbertoAoVivo(String funcionarioId) => fluxoLista(
      vendasCol.where('funcionarioId', isEqualTo: funcionarioId).where('quitada', isEqualTo: false),
      vendaDe);

  Future<Map<String, Produto>> _lerProdutos(OperacaoAtomica op, Iterable<String> ids) async {
    final m = <String, Produto>{};
    for (final id in ids) {
      final d = await op.ler(produtosCol.doc(id));
      if (d.exists) m[id] = produtoDe(d);
    }
    return m;
  }

  @override
  Future<bool> registrar(
      {required Funcionario funcionario, required Map<String, int> qtdPorProduto, required DateTime data}) {
    CicloVenda.validarComprador(funcionario);
    return executor.executar((op) async {
      final produtos = await _lerProdutos(op, qtdPorProduto.keys);
      final calc = MontagemVenda.nova(qtdPorProduto, produtos);
      final ref = vendasCol.doc();
      op.criar(ref, {
        'funcionarioId': funcionario.id,
        'funcionarioNome': funcionario.nome,
        'data': Timestamp.fromDate(data),
        'criadoEm': FieldValue.serverTimestamp(),
        ..._dadosVenda(calc.itens),
      });
      for (final i in calc.itens) {
        op.atualizar(produtosCol.doc(i.produtoId), {'estoque': FieldValue.increment(-i.qtd)});
        op.criar(movsCol.doc(), mov(i.produtoId, i.nome, 'venda', -i.qtd, data, funcionario.nome, ref.id));
      }
      op.atualizar(funcionariosCol.doc(funcionario.id), {
        'compradoCentavos': FieldValue.increment(calc.totalCentavos),
        'saldoCentavos': FieldValue.increment(calc.totalCentavos),
        'unidadesPendentes': FieldValue.increment(calc.unidades),
      });
      registrarAtividade(op, 'registrar_venda', 'vendas',
          entidadeId: ref.id, detalhe: '${funcionario.nome}: ${calc.unidades} un, ${calc.totalCentavos} centavos');
    });
  }

  @override
  Future<bool> editar(Venda venda, Map<String, int> qtdPorProduto, DateTime data) {
    return executor.executar((op) async {
      final vDoc = await op.ler(vendasCol.doc(venda.id));
      if (!vDoc.exists) throw const ErroNegocio('Venda não encontrada.');
      final atual = vendaDe(vDoc);
      CicloVenda.validarEdicao(atual);
      final ids = {...atual.itens.map((i) => i.produtoId), ...qtdPorProduto.keys};
      final produtos = await _lerProdutos(op, ids);
      final calc = MontagemVenda.edicao(atual, qtdPorProduto, produtos);

      for (final e in calc.saidaEstoque.entries) {
        final p = produtos[e.key];
        if (p == null) continue;
        op.atualizar(produtosCol.doc(e.key), {'estoque': FieldValue.increment(-e.value)});
        op.criar(movsCol.doc(), mov(e.key, p.nome, 'edicao', -e.value, DateTime.now(), atual.funcionarioNome, atual.id));
      }
      op.atualizar(vendasCol.doc(venda.id), {
        ..._dadosVenda(calc.itens),
        'data': Timestamp.fromDate(data),
        'editadaEm': FieldValue.serverTimestamp(),
      });
      final diffTotal = calc.totalCentavos - atual.totalCentavos;
      op.atualizar(funcionariosCol.doc(atual.funcionarioId), {
        'compradoCentavos': FieldValue.increment(diffTotal),
        'saldoCentavos': FieldValue.increment(diffTotal),
        'unidadesPendentes': FieldValue.increment(calc.unidades - atual.unidades),
      });
      registrarAtividade(op, 'editar_venda', 'vendas',
          entidadeId: venda.id, detalhe: '${atual.funcionarioNome}: ${atual.totalCentavos} -> ${calc.totalCentavos} centavos');
    });
  }

  @override
  Future<bool> excluir(Venda venda) {
    return executor.executar((op) async {
      final vDoc = await op.ler(vendasCol.doc(venda.id));
      if (!vDoc.exists) throw const ErroNegocio('Venda não encontrada.');
      final atual = vendaDe(vDoc);
      CicloVenda.validarExclusao(atual);
      for (final i in atual.itens) {
        op.atualizar(produtosCol.doc(i.produtoId), {'estoque': FieldValue.increment(i.qtd)});
        op.criar(movsCol.doc(), mov(i.produtoId, i.nome, 'estorno', i.qtd, DateTime.now(), atual.funcionarioNome, atual.id));
      }
      op.atualizar(funcionariosCol.doc(atual.funcionarioId), {
        'compradoCentavos': FieldValue.increment(-atual.totalCentavos),
        'saldoCentavos': FieldValue.increment(-atual.totalCentavos),
        'unidadesPendentes': FieldValue.increment(-atual.unidades),
      });
      op.excluir(vendasCol.doc(venda.id));
      registrarAtividade(op, 'excluir_venda', 'vendas',
          entidadeId: venda.id, detalhe: '${atual.funcionarioNome}: ${atual.totalCentavos} centavos');
    });
  }
}

// ================================================================= PAGAMENTOS

class PagamentoFirestore extends FirestoreBase implements PagamentoRepositorio {
  final VendaRepositorio vendas;
  PagamentoFirestore(super.db, super.auth, super.executor, this.vendas);

  @override
  Stream<Fluxo<List<Pagamento>>> pagamentos({required int limite, String? funcionarioId}) {
    Query<Map<String, dynamic>> q = pagamentosCol;
    if (funcionarioId != null) q = q.where('funcionarioId', isEqualTo: funcionarioId);
    return fluxoLista(q.orderBy('data', descending: true).limit(limite), pagamentoDe);
  }

  @override
  Stream<Fluxo<List<Pagamento>>> pagamentosDesde(DateTime inicio) => fluxoLista(
      pagamentosCol.where('data', isGreaterThanOrEqualTo: Timestamp.fromDate(inicio)).orderBy('data'),
      pagamentoDe);

  @override
  Future<List<GrupoPendente>> gruposPendentes(String funcionarioId, {Pagamento? somandoPagamento}) async {
    final abertas = await vendas.vendasEmAberto(funcionarioId);
    final m = {for (final g in agruparPendencias(abertas)) g.chave: g};
    for (final g in somandoPagamento?.grupos ?? const <GrupoPendente>[]) {
      m[g.chave] = GrupoPendente(
        produtoId: g.produtoId,
        nome: g.nome,
        precoCentavos: g.precoCentavos,
        qtd: (m[g.chave]?.qtd ?? 0) + g.qtd,
      );
    }
    return m.values.toList()..sort((a, b) => a.nome.compareTo(b.nome));
  }

  @override
  Future<bool> registrar({
    required String funcionarioId,
    required String funcionarioNome,
    required Map<String, int> qtdPorChave,
    required DateTime data,
    String obs = '',
  }) async {
    final abertas = await vendas.vendasEmAberto(funcionarioId);
    return executor.executar((op) async {
      // Relê as vendas dentro da operação para usar a versão mais recente.
      final atuais = <Venda>[];
      for (final v in abertas) {
        final d = await op.ler(vendasCol.doc(v.id));
        if (d.exists) atuais.add(vendaDe(d));
      }
      final r = AlocacaoPagamento.alocar(atuais, qtdPorChave);
      final ref = pagamentosCol.doc();
      op.criar(ref, {
        'funcionarioId': funcionarioId,
        'funcionarioNome': funcionarioNome,
        'data': Timestamp.fromDate(data),
        'criadoEm': FieldValue.serverTimestamp(),
        'obs': obs.trim(),
        'itens': r.itensPagamento.map(itemPagamentoParaMapa).toList(),
        'totalCentavos': r.totalCentavos,
        'unidades': r.unidades,
      });
      for (final e in r.vendasAlteradas.entries) {
        op.atualizar(vendasCol.doc(e.key), _dadosVenda(e.value));
      }
      op.atualizar(funcionariosCol.doc(funcionarioId), {
        'pagoCentavos': FieldValue.increment(r.totalCentavos),
        'saldoCentavos': FieldValue.increment(-r.totalCentavos),
        'unidadesPendentes': FieldValue.increment(-r.unidades),
      });
      registrarAtividade(op, 'registrar_pagamento', 'pagamentos',
          entidadeId: ref.id, detalhe: '$funcionarioNome: ${r.unidades} un, ${r.totalCentavos} centavos');
    });
  }

  @override
  Future<bool> excluir(Pagamento pagamento) {
    return executor.executar((op) async {
      final pDoc = await op.ler(pagamentosCol.doc(pagamento.id));
      if (!pDoc.exists) throw const ErroNegocio('Pagamento não encontrado.');
      final pag = pagamentoDe(pDoc);
      final vendasMap = <String, Venda>{};
      for (final id in pag.itens.map((i) => i.vendaId).toSet()) {
        final d = await op.ler(vendasCol.doc(id));
        if (d.exists) vendasMap[id] = vendaDe(d);
      }
      final novos = AlocacaoPagamento.estornar(vendasMap, pag.itens);
      for (final e in novos.entries) {
        op.atualizar(vendasCol.doc(e.key), _dadosVenda(e.value));
      }
      op.atualizar(funcionariosCol.doc(pag.funcionarioId), {
        'pagoCentavos': FieldValue.increment(-pag.totalCentavos),
        'saldoCentavos': FieldValue.increment(pag.totalCentavos),
        'unidadesPendentes': FieldValue.increment(pag.unidades),
      });
      op.excluir(pagamentosCol.doc(pag.id));
      registrarAtividade(op, 'excluir_pagamento', 'pagamentos',
          entidadeId: pag.id, detalhe: '${pag.funcionarioNome}: ${pag.totalCentavos} centavos');
    });
  }

  /// Editar = estornar o pagamento antigo e lançar o novo.
  /// Se o novo falhar, o antigo é lançado de volta.
  @override
  Future<bool> editar(Pagamento antigo, Map<String, int> qtdPorChave, DateTime data, String obs) async {
    await excluir(antigo);
    try {
      return await registrar(
        funcionarioId: antigo.funcionarioId,
        funcionarioNome: antigo.funcionarioNome,
        qtdPorChave: qtdPorChave,
        data: data,
        obs: obs,
      );
    } catch (_) {
      await registrar(
        funcionarioId: antigo.funcionarioId,
        funcionarioNome: antigo.funcionarioNome,
        qtdPorChave: antigo.qtdPorChave,
        data: antigo.data,
        obs: antigo.obs,
      );
      rethrow;
    }
  }
}

// ================================================================= ATIVIDADES

class AtividadeFirestore extends FirestoreBase implements AtividadeRepositorio {
  AtividadeFirestore(super.db, super.auth, super.executor);

  @override
  Stream<Fluxo<List<Atividade>>> atividades({required int limite}) =>
      fluxoLista(atividadesCol.orderBy('data', descending: true).limit(limite), atividadeDe);

  @override
  Future<void> registrar(String acao, String entidade, {String entidadeId = '', String detalhe = ''}) async {
    final uid = auth.currentUser?.uid;
    if (uid == null) return;
    final envio = atividadesCol.doc().set(FirestoreBase.mapaAtividade(uid, acao, entidade, entidadeId, detalhe));
    try {
      await envio.timeout(const Duration(seconds: 3));
    } on TimeoutException {
      // sem conexão: o registro fica na fila e é enviado depois
      envio.ignore();
    }
  }
}

// ============================================================== CONSENTIMENTO

class ConsentimentoFirestore implements ConsentimentoRepositorio {
  final FirebaseFirestore db;
  ConsentimentoFirestore(this.db);

  DocumentReference<Map<String, dynamic>> _ref(String uid) => db.collection('consentimentos').doc(uid);

  @override
  Future<Consentimento?> carregar(String uid) async {
    final d = await comRetentativa(() => _ref(uid).get());
    final m = d.data();
    return m == null ? null : consentimentoDe(m);
  }

  @override
  Future<void> salvar(String uid, Consentimento c) async {
    final existe = (await _ref(uid).get()).exists;
    final dados = <String, dynamic>{
      'analytics': c.analytics,
      'crashlytics': c.crashlytics,
      'versaoPolitica': c.versaoPolitica,
      'atualizadoEm': FieldValue.serverTimestamp(),
      if (!existe) 'aceitoEm': FieldValue.serverTimestamp(),
    };
    final lote = db.batch()
      ..set(_ref(uid), dados, SetOptions(merge: true))
      ..set(db.collection('atividades').doc(), FirestoreBase.mapaAtividade(uid, 'consentimento',
          'consentimentos', uid, 'analytics=${c.analytics}; crashlytics=${c.crashlytics}; politica=${c.versaoPolitica}'));
    final envio = lote.commit();
    try {
      await envio.timeout(const Duration(seconds: 4));
    } on TimeoutException {
      envio.ignore();
    }
  }
}
