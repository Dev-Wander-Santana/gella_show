import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/intl.dart';

/// Erro com mensagem pronta para mostrar ao usuário.
class ErroApp implements Exception {
  final String mensagem;
  const ErroApp(this.mensagem);
  @override
  String toString() => mensagem;
}

final _moeda = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

/// Valores são guardados em centavos (int) para não ter erro de arredondamento.
String reais(int centavos) => _moeda.format(centavos / 100);

String centavosParaTexto(int centavos) =>
    (centavos / 100).toStringAsFixed(2).replaceAll('.', ',');

int? textoParaCentavos(String texto) {
  var s = texto.replaceAll('R\$', '').replaceAll(' ', '').trim();
  if (s.contains(',')) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  }
  final v = double.tryParse(s);
  if (v == null) return null;
  return (v * 100).round();
}

String dataHora(DateTime d) => DateFormat('dd/MM/yyyy HH:mm', 'pt_BR').format(d);
String dataCurta(DateTime d) => DateFormat('dd/MM/yyyy', 'pt_BR').format(d);
String diaMes(DateTime d) => DateFormat('dd/MM', 'pt_BR').format(d);

String soDigitos(String s) => s.replaceAll(RegExp(r'\D'), '');

String telefoneFormatado(String digitos) {
  final d = soDigitos(digitos);
  if (d.length == 11) {
    return '(${d.substring(0, 2)}) ${d.substring(2, 7)}-${d.substring(7)}';
  }
  if (d.length == 10) {
    return '(${d.substring(0, 2)}) ${d.substring(2, 6)}-${d.substring(6)}';
  }
  return d;
}

String mensagemDe(Object e) {
  if (e is ErroApp) return e.mensagem;
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-email':
        return 'Dados de acesso inválidos.';
      case 'too-many-requests':
        return 'Muitas tentativas. Espere alguns minutos e tente de novo.';
      case 'network-request-failed':
        return 'Sem internet. Verifique a conexão.';
      case 'email-already-in-use':
        return 'Esse acesso já existe.';
      default:
        return 'Erro de acesso: ${e.message ?? e.code}';
    }
  }
  if (e is FirebaseException) {
    if (e.code == 'permission-denied') return 'Sem permissão para essa ação.';
    if (e.code == 'unavailable') return 'Sem conexão com o servidor.';
    return 'Erro no servidor: ${e.message ?? e.code}';
  }
  return e.toString();
}
