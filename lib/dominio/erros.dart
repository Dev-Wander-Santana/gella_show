/// Erro de regra de negócio com mensagem pronta para o usuário.
class ErroNegocio implements Exception {
  final String mensagem;
  const ErroNegocio(this.mensagem);

  @override
  String toString() => mensagem;
}
