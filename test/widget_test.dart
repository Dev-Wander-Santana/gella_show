import 'package:flutter_test/flutter_test.dart';
import 'package:gella_show/util/formato.dart';

void main() {
  test('converte texto em centavos', () {
    expect(textoParaCentavos('6,50'), 650);
    expect(textoParaCentavos('6.5'), 650);
    expect(textoParaCentavos('1.200,00'), 120000);
    expect(textoParaCentavos('abc'), isNull);
  });

  test('formata telefone', () {
    expect(telefoneFormatado('11912345678'), '(11) 91234-5678');
  });
}
