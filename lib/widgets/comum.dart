import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../modelos.dart';
import '../tema.dart';
import '../util/formato.dart';

class Carregando extends StatelessWidget {
  const Carregando({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}

class TelaCarregando extends StatelessWidget {
  const TelaCarregando({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(body: Carregando());
}

class Mensagem extends StatelessWidget {
  final String texto;
  final IconData icone;
  const Mensagem(this.texto, {super.key, this.icone = Icons.info_outline});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icone, size: 40, color: Colors.black38),
              const SizedBox(height: 12),
              Text(texto, textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.black54)),
            ],
          ),
        ),
      );
}

/// Limita a largura do conteúdo na versão web.
class LimiteLargura extends StatelessWidget {
  final Widget child;
  final double largura;
  const LimiteLargura({super.key, required this.child, this.largura = 1100});
  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: largura),
          child: child,
        ),
      );
}

class LogoCabecalho extends StatelessWidget {
  const LogoCabecalho({super.key});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset('assets/coracao.png', height: 28),
          const SizedBox(width: 10),
          const Text('Gella Show',
              style: TextStyle(fontWeight: FontWeight.w700, color: corMarca)),
        ],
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
    return Card(
      elevation: 0,
      color: destaque ? corMarca : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: destaque ? corMarca : Colors.black12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icone, size: 18, color: destaque ? Colors.white70 : corMarca),
              const SizedBox(width: 6),
              Expanded(
                child: Text(titulo,
                    style: TextStyle(color: destaque ? Colors.white70 : Colors.black54)),
              ),
            ]),
            const SizedBox(height: 8),
            Text(valor,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: fg)),
            if (detalhe != null) ...[
              const SizedBox(height: 2),
              Text(detalhe!,
                  style: TextStyle(
                      fontSize: 12, color: destaque ? Colors.white70 : Colors.black54)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Distribui cartões em colunas conforme a largura.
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
    final (texto, icone, cor) = switch (status) {
      StatusVenda.quitada => ('Pago', Icons.check_circle, Colors.green.shade700),
      StatusVenda.parcial => ('Parcial', Icons.timelapse, Colors.orange.shade800),
      StatusVenda.aberta => ('Em aberto', Icons.error_outline, corMarca),
    };
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icone, size: 14, color: cor),
      const SizedBox(width: 4),
      Text(texto, style: TextStyle(fontSize: 12, color: cor, fontWeight: FontWeight.w600)),
    ]);
  }
}

class SeletorQuantidade extends StatelessWidget {
  final int valor;
  final int? maximo;
  final ValueChanged<int> aoMudar;
  const SeletorQuantidade(
      {super.key, required this.valor, required this.aoMudar, this.maximo});

  @override
  Widget build(BuildContext context) {
    final podeMais = maximo == null || valor < maximo!;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton.outlined(
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.remove),
        onPressed: valor > 0 ? () => aoMudar(valor - 1) : null,
      ),
      InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () async {
          final n = await pedirNumero(context,
              titulo: 'Quantidade', inicial: valor, maximo: maximo);
          if (n != null) aoMudar(n);
        },
        child: SizedBox(
          width: 44,
          child: Text('$valor',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ),
      ),
      IconButton.filled(
        visualDensity: VisualDensity.compact,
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
          if (d != null) {
            aoMudar(DateTime(d.year, d.month, d.day, data.hour, data.minute));
          }
        },
      );
}

// ------------------------------------------------------------ DIÁLOGOS

void mostrarErro(BuildContext context, Object e) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(mensagemDe(e)),
    backgroundColor: Colors.red.shade800,
  ));
}

void mostrarAviso(BuildContext context, String texto) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
}

/// Executa uma ação mostrando erro se falhar. Retorna true se deu certo.
Future<bool> executar(BuildContext context, Future<void> Function() acao,
    {String? sucesso}) async {
  try {
    await acao();
    if (sucesso != null && context.mounted) mostrarAviso(context, sucesso);
    return true;
  } catch (e) {
    if (context.mounted) mostrarErro(context, e);
    return false;
  }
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
    {required String titulo, int inicial = 0, int? maximo, int minimo = 0}) async {
  final ctrl = TextEditingController(text: inicial == 0 ? '' : '$inicial');
  final chave = GlobalKey<FormState>();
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
            labelText: 'Quantidade',
            helperText: maximo != null ? 'Máximo: $maximo' : null,
          ),
          validator: (v) {
            final n = int.tryParse(v ?? '');
            if (n == null || n < minimo) return 'Número inválido';
            if (maximo != null && n > maximo) return 'Máximo $maximo';
            return null;
          },
          onFieldSubmitted: (_) {
            if (chave.currentState!.validate()) Navigator.pop(ctx, int.parse(ctrl.text));
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            if (chave.currentState!.validate()) Navigator.pop(ctx, int.parse(ctrl.text));
          },
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
