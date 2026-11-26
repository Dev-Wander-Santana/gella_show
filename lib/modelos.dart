import 'package:cloud_firestore/cloud_firestore.dart';

DateTime _data(dynamic v) => v is Timestamp ? v.toDate() : DateTime.now();
int _int(dynamic v) => (v as num?)?.toInt() ?? 0;
String _txt(dynamic v) => (v as String?) ?? '';

class Produto {
  final String id;
  final String nome;
  final String categoria;
  final int precoCentavos;
  final int estoque;
  final bool ativo;
  final int ordem;

  const Produto({
    required this.id,
    required this.nome,
    required this.categoria,
    required this.precoCentavos,
    required this.estoque,
    required this.ativo,
    required this.ordem,
  });

  factory Produto.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? <String, dynamic>{};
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
}

class Funcionario {
  final String id; // = uid do Firebase Auth
  final String nome;
  final String telefone; // só dígitos; é o "PIN de acesso"
  final String email; // e-mail interno de login (não aparece para ninguém)
  final int compradoCentavos;
  final int pagoCentavos;
  final int saldoCentavos;
  final int unidadesPendentes;
  final bool ativo;

  const Funcionario({
    required this.id,
    required this.nome,
    required this.telefone,
    required this.email,
    required this.compradoCentavos,
    required this.pagoCentavos,
    required this.saldoCentavos,
    required this.unidadesPendentes,
    required this.ativo,
  });

  factory Funcionario.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? <String, dynamic>{};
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
}

class ItemVenda {
  final String produtoId;
  final String nome;
  final int precoCentavos; // preço no dia da venda
  final int qtd;
  final int qtdPaga;

  const ItemVenda({
    required this.produtoId,
    required this.nome,
    required this.precoCentavos,
    required this.qtd,
    required this.qtdPaga,
  });

  int get pendente => qtd - qtdPaga;
  int get subtotal => qtd * precoCentavos;
  int get pagoCentavos => qtdPaga * precoCentavos;

  ItemVenda comQtdPaga(int novo) => ItemVenda(
        produtoId: produtoId,
        nome: nome,
        precoCentavos: precoCentavos,
        qtd: qtd,
        qtdPaga: novo,
      );

  factory ItemVenda.fromMap(Map<String, dynamic> m) => ItemVenda(
        produtoId: _txt(m['produtoId']),
        nome: _txt(m['nome']),
        precoCentavos: _int(m['precoCentavos']),
        qtd: _int(m['qtd']),
        qtdPaga: _int(m['qtdPaga']),
      );

  Map<String, dynamic> toMap() => {
        'produtoId': produtoId,
        'nome': nome,
        'precoCentavos': precoCentavos,
        'qtd': qtd,
        'qtdPaga': qtdPaga,
      };
}

enum StatusVenda { aberta, parcial, quitada }

class Venda {
  final String id;
  final String funcionarioId;
  final String funcionarioNome;
  final DateTime data;
  final List<ItemVenda> itens;

  const Venda({
    required this.id,
    required this.funcionarioId,
    required this.funcionarioNome,
    required this.data,
    required this.itens,
  });

  int get totalCentavos => itens.fold(0, (s, i) => s + i.subtotal);
  int get pagoCentavos => itens.fold(0, (s, i) => s + i.pagoCentavos);
  int get faltaCentavos => totalCentavos - pagoCentavos;
  int get unidades => itens.fold(0, (s, i) => s + i.qtd);
  int get unidadesPendentes => itens.fold(0, (s, i) => s + i.pendente);

  StatusVenda get status {
    if (unidadesPendentes == 0) return StatusVenda.quitada;
    if (pagoCentavos > 0) return StatusVenda.parcial;
    return StatusVenda.aberta;
  }

  String get resumo => itens.map((i) => '${i.qtd}× ${i.nome}').join(', ');

  factory Venda.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? <String, dynamic>{};
    final lista = (m['itens'] as List?) ?? const [];
    return Venda(
      id: d.id,
      funcionarioId: _txt(m['funcionarioId']),
      funcionarioNome: _txt(m['funcionarioNome']),
      data: _data(m['data']),
      itens: lista
          .map((e) => ItemVenda.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class ItemPagamento {
  final String vendaId;
  final int indice; // posição do item dentro da venda
  final String produtoId;
  final String nome;
  final int precoCentavos;
  final int qtd;

  const ItemPagamento({
    required this.vendaId,
    required this.indice,
    required this.produtoId,
    required this.nome,
    required this.precoCentavos,
    required this.qtd,
  });

  int get subtotal => qtd * precoCentavos;

  factory ItemPagamento.fromMap(Map<String, dynamic> m) => ItemPagamento(
        vendaId: _txt(m['vendaId']),
        indice: _int(m['indice']),
        produtoId: _txt(m['produtoId']),
        nome: _txt(m['nome']),
        precoCentavos: _int(m['precoCentavos']),
        qtd: _int(m['qtd']),
      );

  Map<String, dynamic> toMap() => {
        'vendaId': vendaId,
        'indice': indice,
        'produtoId': produtoId,
        'nome': nome,
        'precoCentavos': precoCentavos,
        'qtd': qtd,
      };
}

class Pagamento {
  final String id;
  final String funcionarioId;
  final String funcionarioNome;
  final DateTime data;
  final String obs;
  final List<ItemPagamento> itens;

  const Pagamento({
    required this.id,
    required this.funcionarioId,
    required this.funcionarioNome,
    required this.data,
    required this.obs,
    required this.itens,
  });

  int get totalCentavos => itens.fold(0, (s, i) => s + i.subtotal);
  int get unidades => itens.fold(0, (s, i) => s + i.qtd);

  /// Quantidades agrupadas por produto+preço (chave de [GrupoPendente]).
  Map<String, int> get qtdPorChave {
    final m = <String, int>{};
    for (final i in itens) {
      final k = GrupoPendente.chaveDe(i.produtoId, i.precoCentavos);
      m[k] = (m[k] ?? 0) + i.qtd;
    }
    return m;
  }

  List<GrupoPendente> get grupos {
    final m = <String, GrupoPendente>{};
    for (final i in itens) {
      final k = GrupoPendente.chaveDe(i.produtoId, i.precoCentavos);
      m[k] = GrupoPendente(
        produtoId: i.produtoId,
        nome: i.nome,
        precoCentavos: i.precoCentavos,
        qtd: (m[k]?.qtd ?? 0) + i.qtd,
      );
    }
    return m.values.toList()..sort((a, b) => a.nome.compareTo(b.nome));
  }

  String get resumo => grupos.map((g) => '${g.qtd}× ${g.nome}').join(', ');

  factory Pagamento.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? <String, dynamic>{};
    final lista = (m['itens'] as List?) ?? const [];
    return Pagamento(
      id: d.id,
      funcionarioId: _txt(m['funcionarioId']),
      funcionarioNome: _txt(m['funcionarioNome']),
      data: _data(m['data']),
      obs: _txt(m['obs']),
      itens: lista
          .map((e) => ItemPagamento.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

/// Unidades em aberto de um mesmo produto com o mesmo preço.
class GrupoPendente {
  final String produtoId;
  final String nome;
  final int precoCentavos;
  final int qtd;

  const GrupoPendente({
    required this.produtoId,
    required this.nome,
    required this.precoCentavos,
    required this.qtd,
  });

  static String chaveDe(String produtoId, int precoCentavos) =>
      '$produtoId|$precoCentavos';
  String get chave => chaveDe(produtoId, precoCentavos);
  int get totalCentavos => qtd * precoCentavos;
}

List<GrupoPendente> agruparPendencias(Iterable<Venda> vendas) {
  final m = <String, GrupoPendente>{};
  for (final v in vendas) {
    for (final i in v.itens) {
      if (i.pendente <= 0) continue;
      final k = GrupoPendente.chaveDe(i.produtoId, i.precoCentavos);
      m[k] = GrupoPendente(
        produtoId: i.produtoId,
        nome: i.nome,
        precoCentavos: i.precoCentavos,
        qtd: (m[k]?.qtd ?? 0) + i.pendente,
      );
    }
  }
  return m.values.toList()..sort((a, b) => a.nome.compareTo(b.nome));
}

class Movimentacao {
  final String id;
  final String produtoNome;
  final String tipo; // entrada | venda | estorno | edicao | ajuste
  final int qtd; // positivo entra, negativo sai
  final DateTime data;
  final String obs;

  const Movimentacao({
    required this.id,
    required this.produtoNome,
    required this.tipo,
    required this.qtd,
    required this.data,
    required this.obs,
  });

  String get tipoTexto => switch (tipo) {
        'entrada' => 'Entrada',
        'venda' => 'Venda',
        'estorno' => 'Venda excluída (devolvido)',
        'edicao' => 'Venda editada',
        'ajuste' => 'Ajuste de estoque',
        _ => tipo,
      };

  factory Movimentacao.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? <String, dynamic>{};
    return Movimentacao(
      id: d.id,
      produtoNome: _txt(m['produtoNome']),
      tipo: _txt(m['tipo']),
      qtd: _int(m['qtd']),
      data: _data(m['data']),
      obs: _txt(m['obs']),
    );
  }
}
