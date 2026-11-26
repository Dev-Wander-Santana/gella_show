import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../dominio/modelos.dart';
import '../../dominio/regras/ciclo_venda.dart';
import '../../dominio/regras/validacoes.dart';
import '../tema.dart';
import 'formato.dart';
import 'view_model.dart';

class Carregando extends StatelessWidget {
  final String rotulo;
  const Carregando({super.key, this.rotulo = 'Carregando'});
  @override
  Widget build(BuildContext context) => Center(
        child: Semantics(label: rotulo, child: const CircularProgressIndicator()),
      );
}

class TelaCarregando extends StatelessWidget {
  const TelaCarregando({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(body: Carregando());
}

class Mensagem extends StatelessWidget {
  final String texto;
  final IconData icone;
  final Widget? acao;
  const Mensagem(this.texto, {super.key, this.icone = Icons.info_outline, this.acao});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(child: Icon(icone, size: 40, color: Colors.black45)),
              const SizedBox(height: 12),
              Text(texto, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black87)),
              if (acao != null) ...[const SizedBox(height: 12), acao!],
            ],
          ),
        ),
      );
}

/// Mostra o estado certo da tela: carregando, vazio, erro ou o conteúdo.
class EstadoView extends StatelessWidget {
  final EstadoTela estado;
  final String mensagemVazio;
  final IconData iconeVazio;
  final String mensagemErro;
  final VoidCallback? aoTentarDeNovo;
  final WidgetBuilder conteudo;

  const EstadoView({
    super.key,
    required this.estado,
    required this.conteudo,
    this.mensagemVazio = 'Nada por aqui ainda.',
    this.iconeVazio = Icons.inbox_outlined,
    this.mensagemErro = '',
    this.aoTentarDeNovo,
  });

  @override
  Widget build(BuildContext context) => switch (estado) {
        EstadoTela.carregando => const Carregando(),
        EstadoTela.vazio => Mensagem(mensagemVazio, icone: iconeVazio),
        EstadoTela.erro => Mensagem(
            mensagemErro.isEmpty ? 'Não foi possível carregar.' : mensagemErro,
            icone: Icons.cloud_off,
            acao: aoTentarDeNovo == null
                ? null
                : OutlinedButton.icon(
                    onPressed: aoTentarDeNovo,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tentar de novo')),
          ),
        EstadoTela.sucesso => conteudo(context),
      };
}

/// Faixa que avisa quando os dados vêm do cache ou há envio pendente.
class BannerConexao extends StatelessWidget {
  final bool doCache;
  final bool pendente;
  const BannerConexao({super.key, required this.doCache, required this.pendente});

  @override
  Widget build(BuildContext context) {
    if (!doCache && !pendente) return const SizedBox.shrink();
    final texto = pendente
        ? 'Alterações salvas no aparelho, aguardando envio ao servidor.'
        : 'Sem conexão: mostrando os dados salvos no aparelho.';
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        color: const Color(0xFFFFF4E5),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          Icon(pendente ? Icons.cloud_upload_outlined : Icons.cloud_off, color: corAlerta, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(texto, style: const TextStyle(color: Color(0xFF7A3E00)))),
        ]),
      ),
    );
  }
}

class BotaoCarregarMais extends StatelessWidget {
  final bool visivel;
  final bool carregando;
  final VoidCallback aoTocar;
  const BotaoCarregarMais(
      {super.key, required this.visivel, required this.carregando, required this.aoTocar});
  @override
  Widget build(BuildContext context) {
    if (!visivel) return const SizedBox(height: 96);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      child: Center(
        child: carregando
            ? const Carregando(rotulo: 'Carregando mais')
            : OutlinedButton.icon(
                onPressed: aoTocar, icon: const Icon(Icons.expand_more), label: const Text('Carregar mais')),
      ),
    );
  }
}

class LimiteLargura extends StatelessWidget {
  final Widget child;
  final double largura;
  const LimiteLargura({super.key, required this.child, this.largura = 1100});
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: largura), child: child),
      );
}

class LogoCabecalho extends StatelessWidget {
  const LogoCabecalho({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        label: 'Gella Show',
        child: ExcludeSemantics(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Image.asset('assets/coracao.png', height: 28),
            const SizedBox(width: 10),
            const Text('Gella Show', style: TextStyle(fontWeight: FontWeight.w700, color: corMarca)),
          ]),
        ),
      );
}

class CartaoValor extends StatelessWidget {
  final String titulo;
  final String valor;
  final String? detalhe;
  final IconData icone;
  final bool destaque;
  const CartaoValor({
    super.key,
    required this.titulo,
    required this.valor,
    required this.icone,
    this.detalhe,
    this.destaque = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = destaque ? Colors.white : Colors.black87;
    final sub = destaque ? Colors.white : Colors.black54;
    return MergeSemantics(
      child: Card(
        elevation: 0,
        color: destaque ? corMarca : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: destaque ? corMarca : Colors.black12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              ExcludeSemantics(child: Icon(icone, size: 18, color: destaque ? Colors.white : corMarca)),
              const SizedBox(width: 6),
              Expanded(child: Text(titulo, style: TextStyle(color: sub))),
            ]),
            const SizedBox(height: 8),
            Text(valor, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: fg)),
            if (detalhe != null) ...[
              const SizedBox(height: 2),
              Text(detalhe!, style: TextStyle(fontSize: 13, color: sub)),
            ],
          ]),
        ),
      ),
    );
  }
}

class GradeCartoes extends StatelessWidget {
  final List<Widget> filhos;
  final int colunasLargo;
  const GradeCartoes({super.key, required this.filhos, this.colunasLargo = 4});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final colunas = c.maxWidth >= 800 ? colunasLargo : (c.maxWidth >= 420 ? 2 : 1);
        const espaco = 8.0;
        final largura = (c.maxWidth - espaco * (colunas - 1)) / colunas;
        return Wrap(
          spacing: espaco,
          runSpacing: espaco,
          children: [for (final f in filhos) SizedBox(width: largura, child: f)],
        );
      });
}

class ChipStatus extends StatelessWidget {
  final StatusVenda status;
  const ChipStatus(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final (icone, cor) = switch (status) {
      StatusVenda.quitada => (Icons.check_circle, corSucesso),
      StatusVenda.parcial => (Icons.timelapse, corAlerta),
      StatusVenda.aberta => (Icons.error_outline, corMarca),
    };
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icone, size: 14, color: cor),
      const SizedBox(width: 4),
      Text(CicloVenda.nomeDoStatus(status),
          style: TextStyle(fontSize: 12, color: cor, fontWeight: FontWeight.w600)),
    ]);
  }
}

class SeletorQuantidade extends StatelessWidget {
  final int valor;
  final int? maximo;
  final String rotulo;
  final ValueChanged<int> aoMudar;
  const SeletorQuantidade(
      {super.key, required this.valor, required this.aoMudar, this.maximo, this.rotulo = 'item'});

  @override
  Widget build(BuildContext context) {
    final podeMais = maximo == null || valor < maximo!;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton.outlined(
        tooltip: 'Diminuir $rotulo',
        icon: const Icon(Icons.remove),
        onPressed: valor > 0 ? () => aoMudar(valor - 1) : null,
      ),
      Semantics(
        label: 'Quantidade de $rotulo: $valor. Toque para digitar.',
        button: true,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () async {
            final n = await pedirNumero(context, titulo: 'Quantidade de $rotulo', inicial: valor, maximo: maximo);
            if (n != null) aoMudar(n);
          },
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Text('$valor', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ),
      IconButton.filled(
        tooltip: 'Aumentar $rotulo',
        icon: const Icon(Icons.add),
        onPressed: podeMais ? () => aoMudar(valor + 1) : null,
      ),
    ]);
  }
}

class CampoData extends StatelessWidget {
  final DateTime data;
  final ValueChanged<DateTime> aoMudar;
  const CampoData({super.key, required this.data, required this.aoMudar});
  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.event),
        title: const Text('Data'),
        subtitle: Text(dataHora(data)),
        trailing: const Icon(Icons.edit_calendar),
        onTap: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: data,
            firstDate: DateTime(2024),
            lastDate: DateTime.now().add(const Duration(days: 1)),
          );
          if (d != null) aoMudar(DateTime(d.year, d.month, d.day, data.hour, data.minute));
        },
      );
}

// ------------------------------------------------------------- DIÁLOGOS

void mostrarAviso(BuildContext context, String texto, {bool erro = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(texto),
    backgroundColor: erro ? Colors.red.shade800 : null,
  ));
}

/// Mostra o resultado de uma ação da ViewModel. Devolve true se deu certo.
bool mostrarResultado(BuildContext context, Resultado r) {
  if (context.mounted) mostrarAviso(context, r.mensagem, erro: !r.ok);
  return r.ok;
}

Future<bool> confirmar(BuildContext context,
    {required String titulo, required String mensagem, String botao = 'Confirmar'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: Text(mensagem),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(botao)),
      ],
    ),
  );
  return r ?? false;
}

Future<int?> pedirNumero(BuildContext context,
    {required String titulo, int inicial = 0, int? maximo, int minimo = 0}) {
  final ctrl = TextEditingController(text: inicial == 0 ? '' : '$inicial');
  final chave = GlobalKey<FormState>();
  void ok(BuildContext ctx) {
    if (chave.currentState!.validate()) Navigator.pop(ctx, int.parse(ctrl.text));
  }

  return showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: Form(
        key: chave,
        child: TextFormField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
              labelText: 'Quantidade', helperText: maximo != null ? 'Máximo: $maximo' : null),
          validator: (v) => Validacoes.quantidade(v, minimo: minimo, maximo: maximo),
          onFieldSubmitted: (_) => ok(ctx),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(onPressed: () => ok(ctx), child: const Text('OK')),
      ],
    ),
  );
}
