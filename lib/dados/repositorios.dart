// Contratos (interfaces) da camada de dados. As ViewModels dependem só
// destas classes abstratas; as implementações com Firebase ficam em
// dados/firestore/ e podem ser trocadas (ex.: por fakes nos testes).

import '../dominio/modelos.dart';

abstract class AuthRepositorio {
  /// Emite o uid do usuário logado (ou null) sempre que a sessão muda.
  Stream<String?> get sessao;
  String? get uidAtual;
  String? get emailAtual;

  /// true se o usuário entrou com e-mail/senha e ainda não confirmou o e-mail.
  bool get precisaVerificarEmail;

  Future<Perfil> perfilDe(String uid);
  Future<void> entrarAdmin(String email, String senha);
  Future<void> entrarFuncionario(String pin);
  Future<void> entrarComGoogle();
  Future<void> recuperarSenha(String email);
  Future<void> reenviarVerificacao();

  /// Recarrega o usuário e devolve true se o e-mail já foi verificado.
  Future<bool> confirmarVerificacao();
  Future<void> sair();

  /// Exclui a conta do funcionário logado e todos os dados dele.
  Future<void> excluirMinhaConta();
}

abstract class ProdutoRepositorio {
  Stream<Fluxo<List<Produto>>> produtos();
  Future<void> garantirProdutosIniciais();
  Future<bool> salvar({Produto? existente, required String nome, required String categoria, required int precoCentavos});
  Future<bool> alterarAtivo(Produto p, bool ativo);
  Future<bool> entradaEstoque(Produto p, int qtd, String obs);
  Future<bool> ajustarEstoque(Produto p, int novoValor, String obs);
  Stream<Fluxo<List<Movimentacao>>> movimentacoes({required int limite});
}

abstract class FuncionarioRepositorio {
  Stream<Fluxo<List<Funcionario>>> funcionarios();
  Stream<Fluxo<Funcionario?>> funcionario(String id);
  Future<void> criar({required String nome, required String telefone});
  Future<void> editar(Funcionario f, {required String nome, required String telefone});
  Future<bool> alterarAtivo(Funcionario f, bool ativo);
}

abstract class VendaRepositorio {
  Stream<Fluxo<List<Venda>>> vendas({required int limite, String? funcionarioId});
  Stream<Fluxo<List<Venda>>> vendasDesde(DateTime inicio);
  Future<List<Venda>> vendasEmAberto(String funcionarioId);

  /// Vendas ainda não quitadas, em tempo real (para a aba "Devendo").
  Stream<Fluxo<List<Venda>>> vendasEmAbertoAoVivo(String funcionarioId);

  /// Os métodos de escrita devolvem true quando o servidor confirmou e
  /// false quando a alteração ficou na fila para enviar ao reconectar.
  Future<bool> registrar({required Funcionario funcionario, required Map<String, int> qtdPorProduto, required DateTime data});
  Future<bool> editar(Venda venda, Map<String, int> qtdPorProduto, DateTime data);
  Future<bool> excluir(Venda venda);
}

abstract class PagamentoRepositorio {
  Stream<Fluxo<List<Pagamento>>> pagamentos({required int limite, String? funcionarioId});
  Stream<Fluxo<List<Pagamento>>> pagamentosDesde(DateTime inicio);
  Future<List<GrupoPendente>> gruposPendentes(String funcionarioId, {Pagamento? somandoPagamento});
  Future<bool> registrar({required String funcionarioId, required String funcionarioNome, required Map<String, int> qtdPorChave, required DateTime data, String obs = ''});
  Future<bool> editar(Pagamento antigo, Map<String, int> qtdPorChave, DateTime data, String obs);
  Future<bool> excluir(Pagamento pagamento);
}

abstract class AtividadeRepositorio {
  Stream<Fluxo<List<Atividade>>> atividades({required int limite});

  /// Registra uma ação do usuário logado (não bloqueia a interface).
  Future<void> registrar(String acao, String entidade, {String entidadeId = '', String detalhe = ''});
}

abstract class ConsentimentoRepositorio {
  static const versaoPoliticaAtual = '1.0';
  Future<Consentimento?> carregar(String uid);
  Future<void> salvar(String uid, Consentimento c);
}
