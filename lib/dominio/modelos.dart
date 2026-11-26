// Modelos imutáveis do domínio. Não dependem de Flutter nem de Firebase.

enum Perfil { admin, funcionario, semAcesso }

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
    this.ativo = true,
    this.ordem = 0,
  });
}

class Funcionario {
  final String id; // uid do Firebase Auth
  final String nome;
  final String telefone; // só dígitos; é o PIN de acesso
  final String email; // e-mail interno de login
  final int compradoCentavos;
  final int pagoCentavos;
  final int saldoCentavos;
  final int unidadesPendentes;
  final bool ativo;

  const Funcionario({
    required this.id,
    required this.nome,
    required this.telefone,
    this.email = '',
    this.compradoCentavos = 0,
    this.pagoCentavos = 0,
    this.saldoCentavos = 0,
    this.unidadesPendentes = 0,
    this.ativo = true,
  });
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
    this.qtdPaga = 0,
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
}

/// Estados do ciclo de vida de uma venda (ver CicloVenda).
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
    this.obs = '',
    required this.itens,
  });

  int get totalCentavos => itens.fold(0, (s, i) => s + i.subtotal);
  int get unidades => itens.fold(0, (s, i) => s + i.qtd);

  /// Quantidades agrupadas por produto+preço.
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

  static String chaveDe(String produtoId, int precoCentavos) => '$produtoId|$precoCentavos';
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
    this.obs = '',
  });

  String get tipoTexto => switch (tipo) {
        'entrada' => 'Entrada',
        'venda' => 'Venda',
        'estorno' => 'Venda excluída (devolvido)',
        'edicao' => 'Venda editada',
        'ajuste' => 'Ajuste de estoque',
        _ => tipo,
      };
}

/// Registro de atividade (log de auditoria). Imutável também no servidor.
class Atividade {
  final String id;
  final String uid;
  final String acao;
  final String entidade;
  final String entidadeId;
  final String detalhe;
  final DateTime? data; // null enquanto o servidor não confirmou

  const Atividade({
    required this.id,
    required this.uid,
    required this.acao,
    required this.entidade,
    this.entidadeId = '',
    this.detalhe = '',
    this.data,
  });
}

/// Consentimento LGPD do usuário.
class Consentimento {
  final bool analytics; // estatísticas de uso e desempenho
  final bool crashlytics; // relatórios de falhas
  final String versaoPolitica;
  final DateTime? aceitoEm;
  final DateTime? atualizadoEm;

  const Consentimento({
    required this.analytics,
    required this.crashlytics,
    required this.versaoPolitica,
    this.aceitoEm,
    this.atualizadoEm,
  });

  Consentimento copiar({bool? analytics, bool? crashlytics, String? versaoPolitica}) =>
      Consentimento(
        analytics: analytics ?? this.analytics,
        crashlytics: crashlytics ?? this.crashlytics,
        versaoPolitica: versaoPolitica ?? this.versaoPolitica,
        aceitoEm: aceitoEm,
        atualizadoEm: atualizadoEm,
      );
}

/// Dados vindos do servidor ou do cache local.
class Fluxo<T> {
  final T dados;
  final bool doCache; // true: sem conexão, mostrando dados salvos no aparelho
  final bool pendente; // true: há alterações ainda não enviadas ao servidor

  const Fluxo(this.dados, {this.doCache = false, this.pendente = false});
}
