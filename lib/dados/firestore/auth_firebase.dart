
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../dominio/erros.dart';
import '../../dominio/modelos.dart';
import '../../dominio/regras/validacoes.dart';
import '../repositorios.dart';
import 'infra.dart';

/// Login:
/// - Admin: e-mail e senha (com verificação de e-mail) ou conta Google.
/// - Funcionário: digita o telefone no campo "PIN de acesso"; o app procura
///   em acessos/{telefone} o e-mail interno da conta e entra com ele.
class AuthFirebase implements AuthRepositorio {
  static const dominioInterno = 'gellashow.app';
  static String senhaDe(String telefone) => 'GS#${Validacoes.soDigitos(telefone)}';

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  AuthFirebase(this._auth, this._db);

  @override
  Stream<String?> get sessao => _auth.authStateChanges().map((u) => u?.uid);

  @override
  String? get uidAtual => _auth.currentUser?.uid;

  @override
  String? get emailAtual => _auth.currentUser?.email;

  bool _ehContaInterna(User u) => (u.email ?? '').endsWith('@$dominioInterno');

  @override
  bool get precisaVerificarEmail {
    final u = _auth.currentUser;
    if (u == null || u.emailVerified || _ehContaInterna(u)) return false;
    return u.providerData.any((p) => p.providerId == 'password');
  }

  @override
  Future<Perfil> perfilDe(String uid) => comRetentativa(() async {
        if ((await _db.collection('admins').doc(uid).get()).exists) return Perfil.admin;
        if ((await _db.collection('funcionarios').doc(uid).get()).exists) {
          return Perfil.funcionario;
        }
        return Perfil.semAcesso;
      });

  @override
  Future<void> entrarAdmin(String email, String senha) => traduzir(() async {
    Validacoes.exigir(Validacoes.email(email));
    Validacoes.exigir(Validacoes.senha(senha));
    await _auth.signInWithEmailAndPassword(email: email.trim(), password: senha);
  });

  @override
  Future<void> entrarFuncionario(String pin) => traduzir(() async {
    final tel = Validacoes.soDigitos(pin);
    if (tel.length < 10) throw const ErroNegocio('PIN de acesso inválido.');
    final acesso = await comRetentativa(() => _db.collection('acessos').doc(tel).get());
    final email = acesso.data()?['email'] as String?;
    if (!acesso.exists || email == null) {
      throw const ErroNegocio('PIN de acesso não encontrado. Fale com o administrador.');
    }
    await _auth.signInWithEmailAndPassword(email: email, password: senhaDe(tel));
  });

  @override
  Future<void> entrarComGoogle() => traduzir(() async {
    final provedor = GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'});
    if (kIsWeb) {
      await _auth.signInWithPopup(provedor);
    } else {
      await _auth.signInWithProvider(provedor);
    }
  });

  @override
  Future<void> recuperarSenha(String email) => traduzir(() async {
    Validacoes.exigir(Validacoes.email(email));
    await _auth.sendPasswordResetEmail(email: email.trim());
  });

  @override
  Future<void> reenviarVerificacao() => traduzir(() async {
    await _auth.currentUser?.sendEmailVerification();
  });

  @override
  Future<bool> confirmarVerificacao() => traduzir(() async {
    final u = _auth.currentUser;
    if (u == null) return false;
    await u.reload();
    final verificado = _auth.currentUser?.emailVerified ?? false;
    // Atualiza o token para as regras do servidor enxergarem email_verified.
    if (verificado) await _auth.currentUser?.getIdToken(true);
    return verificado;
  });

  @override
  Future<void> sair() => _auth.signOut();

  @override
  Future<void> excluirMinhaConta() => traduzir(() async {
    final u = _auth.currentUser;
    if (u == null) return;
    if ((await _db.collection('admins').doc(u.uid).get()).exists) {
      throw const ErroNegocio('A conta do administrador não pode ser excluída pelo app.');
    }
    final fDoc = await _db.collection('funcionarios').doc(u.uid).get(const GetOptions(source: Source.server));
    if (!fDoc.exists) throw const ErroNegocio('Cadastro não encontrado.');
    final f = funcionarioDe(fDoc);
    if (f.saldoCentavos > 0) {
      throw const ErroNegocio('Você ainda tem valores em aberto. Os dados de compras precisam '
          'ser mantidos até a quitação (LGPD, art. 16). Quite a dívida e tente de novo, '
          'ou fale com o administrador.');
    }

    // Confirma a identidade (exigido pelo Firebase para excluir a conta).
    await u.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: u.email!, password: senhaDe(f.telefone)));

    // Registro de auditoria antes de apagar.
    await _db
        .collection('atividades')
        .doc()
        .set(FirestoreBase.mapaAtividade(u.uid, 'excluir_conta', 'funcionarios', u.uid,
            'Exclusão solicitada pelo próprio usuário'))
        .timeout(const Duration(seconds: 5));

    final vendas = await _db.collection('vendas').where('funcionarioId', isEqualTo: u.uid).get();
    final pags = await _db.collection('pagamentos').where('funcionarioId', isEqualTo: u.uid).get();
    final refs = <Ref>[
      ...vendas.docs.map((d) => d.reference),
      ...pags.docs.map((d) => d.reference),
      _db.collection('consentimentos').doc(u.uid),
      _db.collection('acessos').doc(f.telefone),
    ];
    for (var i = 0; i < refs.length; i += 400) {
      final lote = _db.batch();
      for (final r in refs.skip(i).take(400)) {
        lote.delete(r);
      }
      await lote.commit();
    }
    // O cadastro por último: as regras conferem o saldo nele.
    await _db.collection('funcionarios').doc(u.uid).delete();
    await u.delete();
  });
}
