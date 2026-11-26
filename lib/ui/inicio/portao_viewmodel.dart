import 'dart:async';

import '../../dados/repositorios.dart';
import '../../dados/servicos/observabilidade.dart';
import '../../dominio/modelos.dart';
import '../comum/formato.dart';
import '../comum/view_model.dart';

enum Destino { carregando, inicio, verificarEmail, consentimento, admin, funcionario, semAcesso, erro }

/// Decide qual tela mostrar conforme a sessão, o perfil, a verificação
/// de e-mail e o consentimento LGPD.
class PortaoViewModel extends ViewModelBase {
  final AuthRepositorio auth;
  final ConsentimentoRepositorio consentimentos;
  final AtividadeRepositorio atividades;
  final ObservabilidadeServico obs;

  PortaoViewModel(this.auth, this.consentimentos, this.atividades, this.obs);

  StreamSubscription<String?>? _sub;
  Destino destino = Destino.carregando;
  String? uid;
  Perfil perfil = Perfil.semAcesso;
  String mensagemErro = '';

  void iniciar() {
    _sub = auth.sessao.listen(_aoMudarSessao);
  }

  Future<void> _aoMudarSessao(String? novoUid) async {
    uid = novoUid;
    if (novoUid == null) {
      destino = Destino.inicio;
      await obs.aplicarConsentimento(null);
      await obs.definirUsuario(null);
      notificar();
      return;
    }
    await reavaliar();
  }

  Future<void> reavaliar() async {
    final id = uid;
    if (id == null) return;
    destino = Destino.carregando;
    notificar();
    try {
      perfil = await auth.perfilDe(id);
      if (perfil == Perfil.semAcesso) {
        destino = Destino.semAcesso;
      } else if (perfil == Perfil.admin && auth.precisaVerificarEmail) {
        destino = Destino.verificarEmail;
      } else {
        final c = await consentimentos.carregar(id);
        await obs.aplicarConsentimento(c);
        await obs.definirUsuario(id);
        final valido = c != null && c.versaoPolitica == ConsentimentoRepositorio.versaoPoliticaAtual;
        destino = !valido
            ? Destino.consentimento
            : (perfil == Perfil.admin ? Destino.admin : Destino.funcionario);
      }
    } catch (e) {
      mensagemErro = mensagemDeErro(e);
      destino = Destino.erro;
    }
    notificar();
  }

  Future<void> sair() async {
    await atividades.registrar('logout', 'sessao');
    await auth.sair();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
