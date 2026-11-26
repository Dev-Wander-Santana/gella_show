import 'package:flutter_test/flutter_test.dart';
import 'package:gella_show/dominio/erros.dart';
import 'package:gella_show/dominio/modelos.dart';
import 'package:gella_show/dominio/regras/alocacao_pagamento.dart';
import 'package:gella_show/dominio/regras/ciclo_venda.dart';
import 'package:gella_show/dominio/regras/indicadores.dart';
import 'package:gella_show/dominio/regras/montagem_venda.dart';
import 'package:gella_show/dominio/regras/validacoes.dart';

import '../fakes.dart';

ItemVenda item(String id, int preco, int qtd, [int pago = 0]) =>
    ItemVenda(produtoId: id, nome: id, precoCentavos: preco, qtd: qtd, qtdPaga: pago);

void main() {
  group('Validacoes', () {
    test('converte texto em centavos', () {
      expect(Validacoes.textoParaCentavos('6,50'), 650);
      expect(Validacoes.textoParaCentavos('6.5'), 650);
      expect(Validacoes.textoParaCentavos('1.200,00'), 120000);
      expect(Validacoes.textoParaCentavos('abc'), isNull);
    });

    test('telefone precisa ter DDD + número', () {
      expect(Validacoes.telefone('11912345678'), isNull);
      expect(Validacoes.telefone('1191234567'), isNull);
      expect(Validacoes.telefone('912345678'), isNotNull);
      expect(Validacoes.telefone('119123456789'), isNotNull);
    });

    test('nome, e-mail, senha, preço e quantidade', () {
      expect(Validacoes.nome(' '), isNotNull);
      expect(Validacoes.nome('Ana'), isNull);
      expect(Validacoes.email('a@b.com'), isNull);
      expect(Validacoes.email('ab.com'), isNotNull);
      expect(Validacoes.senha('12345'), isNotNull);
      expect(Validacoes.preco('0'), isNotNull);
      expect(Validacoes.preco('4,00'), isNull);
      expect(Validacoes.quantidade('0'), isNotNull);
      expect(Validacoes.quantidade('0', minimo: 0), isNull);
      expect(Validacoes.quantidade('11', maximo: 10), isNotNull);
    });
  });

  group('CicloVenda', () {
    test('status conforme o que foi pago', () {
      expect(CicloVenda.statusDe([item('a', 100, 2)]), StatusVenda.aberta);
      expect(CicloVenda.statusDe([item('a', 100, 2, 1)]), StatusVenda.parcial);
      expect(CicloVenda.statusDe([item('a', 100, 2, 2)]), StatusVenda.quitada);
    });

    test('pagamento só avança; estorno só volta', () {
      expect(CicloVenda.transicaoPermitida(StatusVenda.aberta, StatusVenda.parcial, porEstorno: false), isTrue);
      expect(CicloVenda.transicaoPermitida(StatusVenda.parcial, StatusVenda.quitada, porEstorno: false), isTrue);
      expect(CicloVenda.transicaoPermitida(StatusVenda.quitada, StatusVenda.aberta, porEstorno: false), isFalse);
      expect(CicloVenda.transicaoPermitida(StatusVenda.quitada, StatusVenda.parcial, porEstorno: true), isTrue);
      expect(CicloVenda.transicaoPermitida(StatusVenda.aberta, StatusVenda.quitada, porEstorno: true), isFalse);
    });

    test('transição inválida explica o motivo', () {
      expect(
        () => CicloVenda.validarTransicao(StatusVenda.quitada, StatusVenda.aberta, porEstorno: false),
        throwsA(isA<ErroNegocio>().having((e) => e.mensagem, 'mensagem', contains('excluir o pagamento'))),
      );
    });

    test('venda com pagamento não pode ser editada nem excluída', () {
      final paga = vendaExemplo('v', DateTime(2026, 1, 1), [item('a', 100, 2, 1)]);
      final aberta = vendaExemplo('v', DateTime(2026, 1, 1), [item('a', 100, 2)]);
      expect(() => CicloVenda.validarEdicao(paga), throwsA(isA<ErroNegocio>()));
      expect(() => CicloVenda.validarExclusao(paga), throwsA(isA<ErroNegocio>()));
      expect(() => CicloVenda.validarEdicao(aberta), returnsNormally);
    });

    test('funcionário desativado não compra', () {
      const inativo = Funcionario(id: 'x', nome: 'X', telefone: '11999999999', ativo: false);
      expect(() => CicloVenda.validarComprador(inativo), throwsA(isA<ErroNegocio>()));
    });
  });

  group('MontagemVenda', () {
    final produtos = {'manga': manga, 'trufado': trufado};

    test('venda nova usa o preço atual e baixa o estoque', () {
      final c = MontagemVenda.nova({'manga': 3, 'trufado': 0}, produtos);
      expect(c.itens, hasLength(1));
      expect(c.totalCentavos, 1200);
      expect(c.saidaEstoque, {'manga': 3});
    });

    test('bloqueia estoque insuficiente e venda vazia', () {
      expect(() => MontagemVenda.nova({'trufado': 6}, produtos),
          throwsA(isA<ErroNegocio>().having((e) => e.mensagem, 'm', contains('Estoque insuficiente'))));
      expect(() => MontagemVenda.nova({}, produtos), throwsA(isA<ErroNegocio>()));
    });

    test('edição mantém o preço antigo e calcula a diferença de estoque', () {
      final atual = vendaExemplo('v', DateTime(2026, 1, 1), [item('manga', 350, 2)]);
      final c = MontagemVenda.edicao(atual, {'manga': 5}, produtos);
      expect(c.itens.single.precoCentavos, 350); // preço do dia da venda
      expect(c.saidaEstoque, {'manga': 3});
    });
  });

  group('AlocacaoPagamento (FIFO)', () {
    final antiga = vendaExemplo('v1', DateTime(2026, 1, 1), [item('manga', 400, 3)]);
    final nova = vendaExemplo('v2', DateTime(2026, 1, 5), [item('manga', 400, 5)]);

    test('paga primeiro a venda mais antiga', () {
      final r = AlocacaoPagamento.alocar([nova, antiga], {'manga|400': 4});
      expect(r.totalCentavos, 1600);
      expect(r.vendasAlteradas['v1']!.single.qtdPaga, 3);
      expect(r.vendasAlteradas['v2']!.single.qtdPaga, 1);
    });

    test('não deixa pagar mais do que deve', () {
      expect(() => AlocacaoPagamento.alocar([antiga], {'manga|400': 4}), throwsA(isA<ErroNegocio>()));
    });

    test('estorno devolve as unidades', () {
      final r = AlocacaoPagamento.alocar([antiga], {'manga|400': 2});
      final paga = vendaExemplo('v1', antiga.data, r.vendasAlteradas['v1']!);
      final volta = AlocacaoPagamento.estornar({'v1': paga}, r.itensPagamento);
      expect(volta['v1']!.single.qtdPaga, 0);
    });
  });

  group('Indicadores', () {
    test('soma vendas, recebimentos e estoque baixo', () {
      final agora = DateTime(2026, 11, 25, 15);
      final inicio = Indicadores.inicioDoPeriodo(7, agora);
      final i = Indicadores.calcular(
        inicio: inicio,
        agora: agora,
        vendas: [vendaExemplo('v', DateTime(2026, 11, 24), [item('Manga', 400, 2)])],
        pagamentos: const [],
        funcionarios: const [Funcionario(id: 'f', nome: 'F', telefone: '1', saldoCentavos: 800)],
        produtos: [manga, trufado],
      );
      expect(i.dias, hasLength(7));
      expect(i.totalVendido, 800);
      expect(i.aReceber, 800);
      expect(i.produtosBaixos, 1); // trufado tem 5
      expect(i.maisVendidos.first.valor, 2);
    });
  });
}
