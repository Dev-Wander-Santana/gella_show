import 'package:intl/intl.dart';

import '../../dominio/erros.dart';
import '../../dominio/regras/validacoes.dart';

final _moeda = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

String reais(int centavos) => _moeda.format(centavos / 100);
String centavosParaTexto(int centavos) => (centavos / 100).toStringAsFixed(2).replaceAll('.', ',');
String dataHora(DateTime d) => DateFormat('dd/MM/yyyy HH:mm', 'pt_BR').format(d);
String dataCurta(DateTime d) => DateFormat('dd/MM/yyyy', 'pt_BR').format(d);
String diaMes(DateTime d) => DateFormat('dd/MM', 'pt_BR').format(d);

String telefoneFormatado(String digitos) {
  final d = Validacoes.soDigitos(digitos);
  if (d.length == 11) return '(${d.substring(0, 2)}) ${d.substring(2, 7)}-${d.substring(7)}';
  if (d.length == 10) return '(${d.substring(0, 2)}) ${d.substring(2, 6)}-${d.substring(6)}';
  return d;
}

/// Mensagem amigável para qualquer erro que chegue à interface.
/// (A camada de dados já converte erros do Firebase em ErroNegocio.)
String mensagemDeErro(Object e) {
  if (e is ErroNegocio) return e.mensagem;
  return 'Algo deu errado. Tente de novo. ($e)';
}
