import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../firebase_options.dart';
import '../modelos.dart';
import '../util/formato.dart';
import 'auth_servico.dart';

final repo = Repositorio();

/// Todo acesso ao Firestore passa por aqui.
///
/// Coleções:
///  admins/{uid}                 -> quem é administrador (criado no console)
///  acessos/{telefone}           -> {email, funcionarioId} para o login por PIN
///  funcionarios/{uid}           -> cadastro + totais (comprado, pago, saldo)
///  produtos/{id}                -> nome, categoria, preço, estoque
///  vendas/{id}                  -> itens com quantidade e quantidade paga
///  pagamentos/{id}              -> quais unidades de quais vendas foram pagas
///  movimentacoes_estoque/{id}   -> histórico de entradas e saídas
class Repositorio {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _produtos => _db.collection('produtos');
  CollectionReference<Map<String, dynamic>> get _funcionarios => _db.collection('funcionarios');
  CollectionReference<Map<String, dynamic>> get _vendas => _db.collection('vendas');
  CollectionReference<Map<String, dynamic>> get _pagamentos => _db.collection('pagamentos');
  CollectionReference<Map<String, dynamic>> get _movs => _db.collection('movimentacoes_estoque');
  CollectionReference<Map<String, dynamic>> get _acessos => _db.collection('acessos');

  Future<bool> ehAdmin(String uid) async =>
      (await _db.collection('admins').doc(uid).get()).exists;

  // ---------------------------------------------------------------- PRODUTOS

  Stream<List<Produto>> produtos() => _produtos
      .orderBy('ordem')
      .snapshots()
      .map((s) => s.docs.map(Produto.fromDoc).toList());

  /// Cadastra o cardápio inicial na primeira vez que o admin entra.
  Future<void> garantirProdutosIniciais() async {
    final existentes = await _produtos.limit(1).get();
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
    final lote = _db.batch();
    for (var i = 0; i < iniciais.length; i++) {
      final (nome, categoria, preco) = iniciais[i];
      lote.set(_produtos.doc(), {
        'nome': nome,
        'categoria': categoria,
        'precoCentavos': preco,
        'estoque': 0,
        'ativo': true,
        'ordem': i,
      });
    }
    await lote.commit();
  }

  Future<void> salvarProduto({
    Produto? existente,
    required String nome,
    required String categoria,
    required int precoCentavos,
  }) async {
    if (nome.trim().isEmpty) throw const ErroApp('Informe o nome.');
    if (precoCentavos <= 0) throw const ErroApp('Informe um preço válido.');
    final dados = {
      'nome': nome.trim(),
      'categoria': categoria.trim().isEmpty ? 'Outros' : categoria.trim(),
      'precoCentavos': precoCentavos,
    };
    if (existente == null) {
      await _produtos.add({
        ...dados,
        'estoque': 0,
        'ativo': true,
        'ordem': DateTime.now().millisecondsSinceEpoch ~/ 1000,
      });
    } else {
      // Mudar o preço não altera vendas antigas: cada venda guarda o preço do dia.
      await _produtos.doc(existente.id).update(dados);
    }
  }

  Future<void> alterarAtivoProduto(Produto p, bool ativo) =>
      _produtos.doc(p.id).update({'ativo': ativo});

  Map<String, dynamic> _mov(String produtoId, String nome, String tipo, int qtd,
          DateTime data, String obs, [String? ref]) =>
      {
        'produtoId': produtoId,
        'produtoNome': nome,
        'tipo': tipo,
        'qtd': qtd,
        'data': Timestamp.fromDate(data),
        'obs': obs,
        if (ref != null) 'ref': ref,
      };

  Future<void> entradaEstoque(Produto p, int qtd, String obs) async {
    if (qtd <= 0) throw const ErroApp('Informe uma quantidade maior que zero.');
    final lote = _db.batch();
    lote.update(_produtos.doc(p.id), {'estoque': FieldValue.increment(qtd)});
    lote.set(_movs.doc(), _mov(p.id, p.nome, 'entrada', qtd, DateTime.now(), obs));
    await lote.commit();
  }

  /// Corrige o estoque para um número exato (ex.: depois de uma contagem).
  Future<void> ajustarEstoque(Produto p, int novoValor, String obs) async {
    if (novoValor < 0) throw const ErroApp('O estoque não pode ser negativo.');
    await _db.runTransaction((tx) async {
      final snap = await tx.get(_produtos.doc(p.id));
      final atual = Produto.fromDoc(snap).estoque;
      final diff = novoValor - atual;
      if (diff == 0) return;
      tx.update(_produtos.doc(p.id), {'estoque': novoValor});
      tx.set(_movs.doc(), _mov(p.id, p.nome, 'ajuste', diff, DateTime.now(), obs));
    });
  }

  Stream<List<Movimentacao>> movimentacoes() => _movs
      .orderBy('data', descending: true)
      .limit(300)
      .snapshots()
      .map((s) => s.docs.map(Movimentacao.fromDoc).toList());

  // ------------------------------------------------------------ FUNCIONÁRIOS

  Stream<List<Funcionario>> funcionarios() => _funcionarios
      .orderBy('nome')
      .snapshots()
      .map((s) => s.docs.map(Funcionario.fromDoc).toList());

  Stream<Funcionario?> funcionario(String id) => _funcionarios
      .doc(id)
      .snapshots()
      .map((d) => d.exists ? Funcionario.fromDoc(d) : null);

  /// Segunda instância do Firebase usada só para criar/alterar contas de
  /// funcionários sem deslogar o admin.
  Future<FirebaseAuth> _authSecundario() async {
    FirebaseApp app;
    try {
      app = Firebase.app('secundario');
    } catch (_) {
      app = await Firebase.initializeApp(
        name: 'secundario',
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    return FirebaseAuth.instanceFor(app: app);
  }

  String _validarTelefone(String telefone) {
    final tel = soDigitos(telefone);
    if (tel.length < 10 || tel.length > 11) {
      throw const ErroApp('Telefone inválido. Use DDD + número, ex.: 11912345678.');
    }
    return tel;
  }

  Future<void> criarFuncionario({required String nome, required String telefone}) async {
    if (nome.trim().isEmpty) throw const ErroApp('Informe o nome.');
    final tel = _validarTelefone(telefone);
    if ((await _acessos.doc(tel).get()).exists) {
      throw const ErroApp('Já existe um funcionário com esse telefone.');
    }
    final auth2 = await _authSecundario();
    final email = 'f${DateTime.now().millisecondsSinceEpoch}@${AuthServico.dominioInterno}';
    final cred = await auth2.createUserWithEmailAndPassword(
      email: email,
      password: AuthServico.senhaDe(tel),
    );
    final uid = cred.user!.uid;
    await auth2.signOut();

    final lote = _db.batch();
    lote.set(_funcionarios.doc(uid), {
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
    lote.set(_acessos.doc(tel), {'email': email, 'funcionarioId': uid});
    await lote.commit();
  }

  Future<void> editarFuncionario(Funcionario f,
      {required String nome, required String telefone}) async {
    if (nome.trim().isEmpty) throw const ErroApp('Informe o nome.');
    final tel = _validarTelefone(telefone);
    final lote = _db.batch();

    if (tel != f.telefone) {
      if ((await _acessos.doc(tel).get()).exists) {
        throw const ErroApp('Já existe um funcionário com esse telefone.');
      }
      // Troca a senha interna da conta para combinar com o novo telefone.
      final auth2 = await _authSecundario();
      final cred = await auth2.signInWithEmailAndPassword(
        email: f.email,
        password: AuthServico.senhaDe(f.telefone),
      );
      await cred.user!.updatePassword(AuthServico.senhaDe(tel));
      await auth2.signOut();
      lote.delete(_acessos.doc(f.telefone));
      if (f.ativo) {
        lote.set(_acessos.doc(tel), {'email': f.email, 'funcionarioId': f.id});
      }
    }
    lote.update(_funcionarios.doc(f.id), {'nome': nome.trim(), 'telefone': tel});
    await lote.commit();

    // Atualiza o nome guardado nas vendas e pagamentos.
    if (nome.trim() != f.nome) {
      final novoNome = {'funcionarioNome': nome.trim()};
      final vendas = await _vendas.where('funcionarioId', isEqualTo: f.id).get();
      final pags = await _pagamentos.where('funcionarioId', isEqualTo: f.id).get();
      final docs = [...vendas.docs, ...pags.docs];
      for (var i = 0; i < docs.length; i += 400) {
        final l = _db.batch();
        for (final d in docs.skip(i).take(400)) {
          l.update(d.reference, novoNome);
        }
        await l.commit();
      }
    }
  }

  /// Desativado: não consegue mais entrar e não aparece para novas vendas.
  /// O histórico e a dívida continuam guardados.
  Future<void> alterarAtivoFuncionario(Funcionario f, bool ativo) async {
    final lote = _db.batch();
    if (ativo) {
      final ac = await _acessos.doc(f.telefone).get();
      if (ac.exists && ac.data()?['funcionarioId'] != f.id) {
        throw const ErroApp('Outro funcionário está usando esse telefone.');
      }
      lote.set(_acessos.doc(f.telefone), {'email': f.email, 'funcionarioId': f.id});
    } else {
      lote.delete(_acessos.doc(f.telefone));
    }
    lote.update(_funcionarios.doc(f.id), {'ativo': ativo});
    await lote.commit();
  }

  // ------------------------------------------------------------------ VENDAS

  Stream<List<Venda>> vendasRecentes({int limite = 300}) => _vendas
      .orderBy('data', descending: true)
      .limit(limite)
      .snapshots()
      .map((s) => s.docs.map(Venda.fromDoc).toList());

  Stream<List<Venda>> vendasDesde(DateTime inicio) => _vendas
      .where('data', isGreaterThanOrEqualTo: Timestamp.fromDate(inicio))
      .orderBy('data')
      .snapshots()
      .map((s) => s.docs.map(Venda.fromDoc).toList());

  Stream<List<Venda>> vendasDoFuncionario(String funcionarioId) => _vendas
      .where('funcionarioId', isEqualTo: funcionarioId)
      .snapshots()
      .map((s) => s.docs.map(Venda.fromDoc).toList()
        ..sort((a, b) => b.data.compareTo(a.data)));

  Map<String, dynamic> _dadosVenda(List<ItemVenda> itens) {
    final total = itens.fold<int>(0, (s, i) => s + i.subtotal);
    final pago = itens.fold<int>(0, (s, i) => s + i.pagoCentavos);
    return {
      'itens': itens.map((i) => i.toMap()).toList(),
      'totalCentavos': total,
      'pagoCentavos': pago,
      'unidades': itens.fold<int>(0, (s, i) => s + i.qtd),
      'quitada': itens.every((i) => i.pendente == 0),
    };
  }

  Map<String, int> _soPositivos(Map<String, int> m) =>
      Map.fromEntries(m.entries.where((e) => e.value > 0));

  Future<void> registrarVenda({
    required String funcionarioId,
    required String funcionarioNome,
    required Map<String, int> qtdPorProduto,
    required DateTime data,
  }) async {
    final pedido = _soPositivos(qtdPorProduto);
    if (pedido.isEmpty) throw const ErroApp('Escolha pelo menos um produto.');

    await _db.runTransaction((tx) async {
      final itens = <ItemVenda>[];
      for (final e in pedido.entries) {
        final snap = await tx.get(_produtos.doc(e.key));
        if (!snap.exists) throw const ErroApp('Produto não encontrado.');
        final p = Produto.fromDoc(snap);
        if (p.estoque < e.value) {
          throw ErroApp('Estoque insuficiente de ${p.nome}: tem ${p.estoque}. '
              'Lance a entrada no estoque antes.');
        }
        itens.add(ItemVenda(
          produtoId: p.id,
          nome: p.nome,
          precoCentavos: p.precoCentavos,
          qtd: e.value,
          qtdPaga: 0,
        ));
      }
      final total = itens.fold<int>(0, (s, i) => s + i.subtotal);
      final unidades = itens.fold<int>(0, (s, i) => s + i.qtd);

      final vendaRef = _vendas.doc();
      tx.set(vendaRef, {
        'funcionarioId': funcionarioId,
        'funcionarioNome': funcionarioNome,
        'data': Timestamp.fromDate(data),
        ..._dadosVenda(itens),
      });
      for (final i in itens) {
        tx.update(_produtos.doc(i.produtoId), {'estoque': FieldValue.increment(-i.qtd)});
        tx.set(_movs.doc(),
            _mov(i.produtoId, i.nome, 'venda', -i.qtd, data, funcionarioNome, vendaRef.id));
      }
      tx.update(_funcionarios.doc(funcionarioId), {
        'compradoCentavos': FieldValue.increment(total),
        'saldoCentavos': FieldValue.increment(total),
        'unidadesPendentes': FieldValue.increment(unidades),
      });
    });
  }

  /// Só é possível editar venda sem nenhum pagamento.
  Future<void> editarVenda(Venda venda, Map<String, int> qtdPorProduto, DateTime data) async {
    final novos = _soPositivos(qtdPorProduto);
    if (novos.isEmpty) {
      throw const ErroApp('Para tirar todos os itens, exclua a venda.');
    }
    await _db.runTransaction((tx) async {
      final vSnap = await tx.get(_vendas.doc(venda.id));
      if (!vSnap.exists) throw const ErroApp('Venda não encontrada.');
      final atual = Venda.fromDoc(vSnap);
      if (atual.pagoCentavos > 0) {
        throw const ErroApp('Esta venda já tem pagamento. Exclua o pagamento antes de editar.');
      }
      final antigos = <String, int>{};
      final itemAntigo = <String, ItemVenda>{};
      for (final i in atual.itens) {
        antigos[i.produtoId] = (antigos[i.produtoId] ?? 0) + i.qtd;
        itemAntigo[i.produtoId] = i;
      }
      final ids = {...antigos.keys, ...novos.keys};
      final produtos = <String, Produto>{};
      for (final id in ids) {
        final s = await tx.get(_produtos.doc(id));
        if (s.exists) produtos[id] = Produto.fromDoc(s);
      }

      final itens = <ItemVenda>[];
      for (final e in novos.entries) {
        final p = produtos[e.key];
        final antigo = itemAntigo[e.key];
        if (p == null && antigo == null) throw const ErroApp('Produto não encontrado.');
        final disponivel = (p?.estoque ?? 0) + (antigos[e.key] ?? 0);
        final nome = antigo?.nome ?? p!.nome;
        if (e.value > disponivel) {
          throw ErroApp('Estoque insuficiente de $nome: tem $disponivel.');
        }
        itens.add(ItemVenda(
          produtoId: e.key,
          nome: nome,
          precoCentavos: antigo?.precoCentavos ?? p!.precoCentavos,
          qtd: e.value,
          qtdPaga: 0,
        ));
      }

      for (final id in ids) {
        final diff = (novos[id] ?? 0) - (antigos[id] ?? 0);
        if (diff == 0 || produtos[id] == null) continue;
        tx.update(_produtos.doc(id), {'estoque': FieldValue.increment(-diff)});
        tx.set(_movs.doc(), _mov(id, produtos[id]!.nome, 'edicao', -diff, DateTime.now(),
            atual.funcionarioNome, atual.id));
      }

      final novoTotal = itens.fold<int>(0, (s, i) => s + i.subtotal);
      final novasUn = itens.fold<int>(0, (s, i) => s + i.qtd);
      tx.update(_vendas.doc(venda.id), {
        ..._dadosVenda(itens),
        'data': Timestamp.fromDate(data),
        'editadaEm': FieldValue.serverTimestamp(),
      });
      tx.update(_funcionarios.doc(atual.funcionarioId), {
        'compradoCentavos': FieldValue.increment(novoTotal - atual.totalCentavos),
        'saldoCentavos': FieldValue.increment(novoTotal - atual.totalCentavos),
        'unidadesPendentes': FieldValue.increment(novasUn - atual.unidades),
      });
    });
  }

  /// Exclui a venda e devolve os picolés ao estoque.
  Future<void> excluirVenda(Venda venda) async {
    await _db.runTransaction((tx) async {
      final vSnap = await tx.get(_vendas.doc(venda.id));
      if (!vSnap.exists) throw const ErroApp('Venda não encontrada.');
      final atual = Venda.fromDoc(vSnap);
      if (atual.pagoCentavos > 0) {
        throw const ErroApp('Esta venda já tem pagamento. Exclua o pagamento antes.');
      }
      for (final i in atual.itens) {
        tx.update(_produtos.doc(i.produtoId), {'estoque': FieldValue.increment(i.qtd)});
        tx.set(_movs.doc(), _mov(i.produtoId, i.nome, 'estorno', i.qtd, DateTime.now(),
            atual.funcionarioNome, atual.id));
      }
      tx.update(_funcionarios.doc(atual.funcionarioId), {
        'compradoCentavos': FieldValue.increment(-atual.totalCentavos),
        'saldoCentavos': FieldValue.increment(-atual.totalCentavos),
        'unidadesPendentes': FieldValue.increment(-atual.unidades),
      });
      tx.delete(_vendas.doc(venda.id));
    });
  }

  // -------------------------------------------------------------- PAGAMENTOS

  Stream<List<Pagamento>> pagamentosRecentes({int limite = 300}) => _pagamentos
      .orderBy('data', descending: true)
      .limit(limite)
      .snapshots()
      .map((s) => s.docs.map(Pagamento.fromDoc).toList());

  Stream<List<Pagamento>> pagamentosDesde(DateTime inicio) => _pagamentos
      .where('data', isGreaterThanOrEqualTo: Timestamp.fromDate(inicio))
      .orderBy('data')
      .snapshots()
      .map((s) => s.docs.map(Pagamento.fromDoc).toList());

  Stream<List<Pagamento>> pagamentosDoFuncionario(String funcionarioId) => _pagamentos
      .where('funcionarioId', isEqualTo: funcionarioId)
      .snapshots()
      .map((s) => s.docs.map(Pagamento.fromDoc).toList()
        ..sort((a, b) => b.data.compareTo(a.data)));

  Future<List<Venda>> _vendasEmAberto(String funcionarioId) async {
    final s = await _vendas
        .where('funcionarioId', isEqualTo: funcionarioId)
        .where('quitada', isEqualTo: false)
        .get();
    return s.docs.map(Venda.fromDoc).toList()..sort((a, b) => a.data.compareTo(b.data));
  }

  /// O que o funcionário deve, por produto/preço. Ao editar um pagamento,
  /// as unidades dele voltam a contar como pendentes.
  Future<List<GrupoPendente>> gruposPendentes(String funcionarioId,
      {Pagamento? somandoPagamento}) async {
    final abertas = await _vendasEmAberto(funcionarioId);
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

  /// Dá baixa nas unidades escolhidas, começando pelas vendas mais antigas.
  Future<void> registrarPagamento({
    required String funcionarioId,
    required String funcionarioNome,
    required Map<String, int> qtdPorChave,
    required DateTime data,
    String obs = '',
  }) async {
    final pedido = _soPositivos(qtdPorChave);
    if (pedido.isEmpty) throw const ErroApp('Escolha pelo menos uma unidade para pagar.');
    final abertas = await _vendasEmAberto(funcionarioId);

    await _db.runTransaction((tx) async {
      final vendas = <Venda>[];
      for (final v in abertas) {
        final s = await tx.get(_vendas.doc(v.id));
        if (s.exists) vendas.add(Venda.fromDoc(s));
      }
      vendas.sort((a, b) => a.data.compareTo(b.data));

      final restante = Map<String, int>.from(pedido);
      final itensPag = <ItemPagamento>[];
      final alteradas = <String, List<ItemVenda>>{};

      for (final v in vendas) {
        List<ItemVenda>? itens;
        for (var idx = 0; idx < v.itens.length; idx++) {
          final it = v.itens[idx];
          final k = GrupoPendente.chaveDe(it.produtoId, it.precoCentavos);
          final falta = restante[k] ?? 0;
          if (falta <= 0 || it.pendente <= 0) continue;
          final q = min(falta, it.pendente);
          itens ??= List<ItemVenda>.from(v.itens);
          itens[idx] = it.comQtdPaga(it.qtdPaga + q);
          restante[k] = falta - q;
          itensPag.add(ItemPagamento(
            vendaId: v.id,
            indice: idx,
            produtoId: it.produtoId,
            nome: it.nome,
            precoCentavos: it.precoCentavos,
            qtd: q,
          ));
        }
        if (itens != null) alteradas[v.id] = itens;
      }
      if (restante.values.any((q) => q > 0)) {
        throw const ErroApp('As pendências mudaram. Abra a tela de novo e confira.');
      }

      final total = itensPag.fold<int>(0, (s, i) => s + i.subtotal);
      final unidades = itensPag.fold<int>(0, (s, i) => s + i.qtd);
      tx.set(_pagamentos.doc(), {
        'funcionarioId': funcionarioId,
        'funcionarioNome': funcionarioNome,
        'data': Timestamp.fromDate(data),
        'obs': obs.trim(),
        'itens': itensPag.map((i) => i.toMap()).toList(),
        'totalCentavos': total,
        'unidades': unidades,
      });
      for (final e in alteradas.entries) {
        tx.update(_vendas.doc(e.key), _dadosVenda(e.value));
      }
      tx.update(_funcionarios.doc(funcionarioId), {
        'pagoCentavos': FieldValue.increment(total),
        'saldoCentavos': FieldValue.increment(-total),
        'unidadesPendentes': FieldValue.increment(-unidades),
      });
    });
  }

  /// Exclui o pagamento e as unidades voltam a ficar pendentes.
  Future<void> excluirPagamento(Pagamento pagamento) async {
    await _db.runTransaction((tx) async {
      final pSnap = await tx.get(_pagamentos.doc(pagamento.id));
      if (!pSnap.exists) throw const ErroApp('Pagamento não encontrado.');
      final pag = Pagamento.fromDoc(pSnap);

      final itensPorVenda = <String, List<ItemVenda>>{};
      for (final id in pag.itens.map((i) => i.vendaId).toSet()) {
        final s = await tx.get(_vendas.doc(id));
        if (s.exists) itensPorVenda[id] = List<ItemVenda>.from(Venda.fromDoc(s).itens);
      }
      for (final it in pag.itens) {
        final lista = itensPorVenda[it.vendaId];
        if (lista == null || it.indice >= lista.length) continue;
        final iv = lista[it.indice];
        if (iv.produtoId != it.produtoId) continue;
        lista[it.indice] = iv.comQtdPaga(max(0, iv.qtdPaga - it.qtd));
      }
      for (final e in itensPorVenda.entries) {
        tx.update(_vendas.doc(e.key), _dadosVenda(e.value));
      }
      tx.update(_funcionarios.doc(pag.funcionarioId), {
        'pagoCentavos': FieldValue.increment(-pag.totalCentavos),
        'saldoCentavos': FieldValue.increment(pag.totalCentavos),
        'unidadesPendentes': FieldValue.increment(pag.unidades),
      });
      tx.delete(_pagamentos.doc(pag.id));
    });
  }

  /// Editar = desfazer o pagamento antigo e lançar o novo.
  /// Se o novo falhar, o antigo é lançado de volta.
  Future<void> editarPagamento(Pagamento antigo, Map<String, int> qtdPorChave,
      DateTime data, String obs) async {
    await excluirPagamento(antigo);
    try {
      await registrarPagamento(
        funcionarioId: antigo.funcionarioId,
        funcionarioNome: antigo.funcionarioNome,
        qtdPorChave: qtdPorChave,
        data: data,
        obs: obs,
      );
    } catch (e) {
      await registrarPagamento(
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
