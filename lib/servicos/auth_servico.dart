import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../util/formato.dart';

final auth = AuthServico();

/// Login:
/// - Admin: e-mail e senha criados no console do Firebase.
/// - Funcionário: digita o telefone no campo "PIN de acesso". O app procura
///   em `acessos/{telefone}` o e-mail interno da conta e entra com ele.
class AuthServico {
  static const dominioInterno = 'gellashow.app';

  /// Senha interna da conta do funcionário (derivada do telefone).
  static String senhaDe(String telefone) => 'GS#${soDigitos(telefone)}';

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> entrarAdmin(String email, String senha) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: senha,
    );
  }

  Future<void> entrarFuncionario(String pin) async {
    final tel = soDigitos(pin);
    if (tel.length < 10) throw const ErroApp('PIN de acesso inválido.');
    final acesso = await _db.collection('acessos').doc(tel).get();
    final email = acesso.data()?['email'] as String?;
    if (!acesso.exists || email == null) {
      throw const ErroApp('PIN de acesso não encontrado. Fale com o administrador.');
    }
    await _auth.signInWithEmailAndPassword(email: email, password: senhaDe(tel));
  }

  Future<void> sair() => _auth.signOut();
}
