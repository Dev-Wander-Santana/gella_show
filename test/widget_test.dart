// Os testes ficam em test/unidade (regras e ViewModels) e test/widget (telas).
import 'package:flutter_test/flutter_test.dart';
import 'package:gella_show/ui/comum/formato.dart';

void main() {
  test('formata telefone', () {
    expect(telefoneFormatado('11912345678'), '(11) 91234-5678');
  });
}
