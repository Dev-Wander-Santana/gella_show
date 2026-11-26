import '../erros.dart';
import '../modelos.dart';

/// Ciclo de vida da venda fiado.
///
///   aberta ──pagamento parcial──▶ parcial ──pagamento do resto──▶ quitada
///   aberta ──pagamento total────────────────────────────────────▶ quitada
///
/// Voltar de quitada/parcial para um estado anterior só acontece por
/// ESTORNO (exclusão do pagamento que causou a mudança). Uma venda com
/// qualquer pagamento não pode ser editada nem excluída.
class CicloVenda {
  static StatusVenda statusDe(List<ItemVenda> itens) {
    final pendente = itens.fold<int>(0, (s, i) => s + i.pendente);
    final pago = itens.fold<int>(0, (s, i) => s + i.qtdPaga);
    if (pendente == 0) return StatusVenda.quitada;
    if (pago > 0) return StatusVenda.parcial;
    return StatusVenda.aberta;
  }

  static String nomeDoStatus(StatusVenda s) => switch (s) {
        StatusVenda.aberta => 'Em aberto',
        StatusVenda.parcial => 'Parcial',
        StatusVenda.quitada => 'Pago',
      };

  /// Transições permitidas. [porEstorno] = mudança causada pela exclusão
  /// de um pagamento.
  static bool transicaoPermitida(StatusVenda de, StatusVenda para,
      {required bool porEstorno}) {
    if (de == para) return true;
    if (porEstorno) {
      // estorno só pode "voltar" o estado
      return para.index < de.index;
    }
    // pagamento só pode "avançar" o estado
    return para.index > de.index;
  }

  static void validarTransicao(StatusVenda de, StatusVenda para, {required bool porEstorno}) {
    if (!transicaoPermitida(de, para, porEstorno: porEstorno)) {
      throw ErroNegocio(porEstorno
          ? 'Operação inválida: um estorno não pode avançar a venda de '
              '"${nomeDoStatus(de)}" para "${nomeDoStatus(para)}".'
          : 'Operação inválida: a venda não pode voltar de '
              '"${nomeDoStatus(de)}" para "${nomeDoStatus(para)}" sem excluir o pagamento.');
    }
  }

  static bool podeEditar(Venda v) => v.pagoCentavos == 0;
  static bool podeExcluir(Venda v) => v.pagoCentavos == 0;

  static void validarEdicao(Venda v) {
    if (!podeEditar(v)) {
      throw const ErroNegocio(
          'Esta venda já tem pagamento. Exclua o pagamento antes de editar.');
    }
  }

  static void validarExclusao(Venda v) {
    if (!podeExcluir(v)) {
      throw const ErroNegocio(
          'Esta venda já tem pagamento. Exclua o pagamento antes de excluir a venda.');
    }
  }

  /// Funcionário desativado não pode receber vendas novas.
  static void validarComprador(Funcionario f) {
    if (!f.ativo) {
      throw ErroNegocio('${f.nome} está desativado e não pode receber vendas.');
    }
  }
}
