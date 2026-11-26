import '../../dados/repositorios.dart';
import '../../dados/servicos/observabilidade.dart';
import '../comum/formato.dart';
import '../comum/view_model.dart';

class LoginViewModel extends ViewModelBase {
  final AuthRepositorio auth;
  final AtividadeRepositorio atividades;
  final ObservabilidadeServico obs;
  LoginViewModel(this.auth, this.atividades, this.obs);

  bool carregando = false;
  String? erro;

  Future<bool> _entrar(String metodo, Future<void> Function() f) async {
    carregando = true;
    erro = null;
    notificar();
    try {
      await obs.medir('login_$metodo', f);
      await atividades.registrar('login', 'sessao', detalhe: metodo);
      await obs.evento('login', {'metodo': metodo});
      return true;
    } catch (e) {
      erro = mensagemDeErro(e);
      return false;
    } finally {
      carregando = false;
      notificar();
    }
  }

  Future<bool> entrarFuncionario(String pin) => _entrar('pin', () => auth.entrarFuncionario(pin));
  Future<bool> entrarAdmin(String email, String senha) =>
      _entrar('email', () => auth.entrarAdmin(email, senha));
  Future<bool> entrarComGoogle() => _entrar('google', auth.entrarComGoogle);

  Future<Resultado> recuperarSenha(String email) async {
    try {
      await auth.recuperarSenha(email);
      return const Resultado.ok('Enviamos um link para redefinir a senha. Confira seu e-mail.');
    } catch (e) {
      return Resultado.erro(mensagemDeErro(e));
    }
  }
}

class VerificarEmailViewModel extends ViewModelBase {
  final AuthRepositorio auth;
  VerificarEmailViewModel(this.auth);

  bool carregando = false;
  String? get email => auth.emailAtual;

  Future<Resultado> reenviar() async {
    try {
      await auth.reenviarVerificacao();
      return Resultado.ok('E-mail de verificação enviado para $email.');
    } catch (e) {
      return Resultado.erro(mensagemDeErro(e));
    }
  }

  /// true se o e-mail já foi confirmado.
  Future<bool> confirmar() async {
    carregando = true;
    notificar();
    try {
      return await auth.confirmarVerificacao();
    } catch (_) {
      return false;
    } finally {
      carregando = false;
      notificar();
    }
  }

  Future<void> sair() => auth.sair();
}
