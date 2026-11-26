import '../erros.dart';

/// Validações de formulário usadas pelas telas e pelos repositórios.
/// Cada função devolve null quando o valor é válido, ou a mensagem de erro.
class Validacoes {
  static String soDigitos(String s) => s.replaceAll(RegExp(r'\D'), '');

  static String? nome(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Informe o nome.';
    if (t.length < 2) return 'Nome muito curto.';
    if (t.length > 60) return 'Use no máximo 60 caracteres.';
    return null;
  }

  static String? telefone(String? v) {
    final d = soDigitos(v ?? '');
    if (d.length < 10 || d.length > 11) {
      return 'Telefone inválido. Use DDD + número, ex.: 11912345678.';
    }
    return null;
  }

  static String? email(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Informe o e-mail.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)) return 'E-mail inválido.';
    return null;
  }

  static String? senha(String? v) {
    if ((v ?? '').length < 6) return 'A senha tem pelo menos 6 caracteres.';
    return null;
  }

  /// Converte "6,50", "6.5" ou "1.200,00" em centavos.
  static int? textoParaCentavos(String texto) {
    var s = texto.replaceAll('R\$', '').replaceAll(' ', '').trim();
    if (s.contains(',')) s = s.replaceAll('.', '').replaceAll(',', '.');
    final v = double.tryParse(s);
    if (v == null) return null;
    return (v * 100).round();
  }

  static String? preco(String? v) {
    final c = textoParaCentavos(v ?? '');
    if (c == null || c <= 0) return 'Preço inválido.';
    if (c > 100000) return 'Preço acima de R\$ 1.000,00. Confira o valor.';
    return null;
  }

  static String? quantidade(String? v, {int minimo = 1, int? maximo}) {
    final n = int.tryParse(v ?? '');
    if (n == null) return 'Informe um número.';
    if (n < minimo) return minimo == 0 ? 'Não pode ser negativo.' : 'Deve ser maior que zero.';
    if (maximo != null && n > maximo) return 'Máximo: $maximo.';
    return null;
  }

  /// Lança [ErroNegocio] se a mensagem não for nula.
  static void exigir(String? mensagem) {
    if (mensagem != null) throw ErroNegocio(mensagem);
  }
}
