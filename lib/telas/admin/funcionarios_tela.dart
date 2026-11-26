import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../modelos.dart';
import '../../servicos/repositorio.dart';
import '../../tema.dart';
import '../../util/formato.dart';
import '../../widgets/comum.dart';
import '../../widgets/extrato_funcionario.dart';
import 'nova_venda_tela.dart';
import 'novo_pagamento_tela.dart';

class FuncionariosTela extends StatefulWidget {
  const FuncionariosTela({super.key});
  @override
  State<FuncionariosTela> createState() => _FuncionariosTelaState();
}

class _FuncionariosTelaState extends State<FuncionariosTela> {
  late final Stream<List<Funcionario>> _funcs = repo.funcionarios();
  String _busca = '';
  bool _inativos = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_funcionarios',
        icon: const Icon(Icons.person_add),
        label: const Text('Novo funcionário'),
        onPressed: () => abrirFormFuncionario(context),
      ),
      body: LimiteLargura(
        child: StreamBuilder<List<Funcionario>>(
          stream: _funcs,
          builder: (context, s) {
            if (s.hasError) return Mensagem(mensagemDe(s.error!));
            if (!s.hasData) return const Carregando();
            final todos = s.data!;
            final aReceber = todos.fold<int>(0, (t, f) => t + f.saldoCentavos);
            final busca = _busca.toLowerCase();
            final lista = todos
                .where((f) => _inativos || f.ativo)
                .where((f) =>
                    busca.isEmpty ||
                    f.nome.toLowerCase().contains(busca) ||
                    f.telefone.contains(busca))
                .toList();
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Buscar por nome ou telefone',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _busca = v),
                ),
                Row(children: [
                  Expanded(
                    child: Text('Total a receber: ${reais(aReceber)}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  const Text('Mostrar inativos'),
                  Switch(value: _inativos, onChanged: (v) => setState(() => _inativos = v)),
                ]),
                if (lista.isEmpty)
                  const Mensagem('Nenhum funcionário encontrado.', icone: Icons.people_outline),
                for (final f in lista)
                  Card(
                    elevation: 0,
                    color: Colors.white,
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: Colors.black12)),
                    child: ListTile(
                      onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => FuncionarioDetalheTela(funcionarioId: f.id))),
                      leading: CircleAvatar(
                        backgroundColor: f.ativo ? const Color(0xFFFBE9E7) : Colors.black12,
                        child: Text(f.nome.isEmpty ? '?' : f.nome[0].toUpperCase(),
                            style: const TextStyle(color: corMarca, fontWeight: FontWeight.w700)),
                      ),
                      title: Text(f.ativo ? f.nome : '${f.nome} (inativo)'),
                      subtitle: Text(telefoneFormatado(f.telefone)),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(reais(f.saldoCentavos),
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: f.saldoCentavos > 0 ? corMarca : Colors.green.shade800)),
                          Text('${f.unidadesPendentes} un',
                              style: const TextStyle(fontSize: 12, color: Colors.black54)),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

Future<void> abrirFormFuncionario(BuildContext context, {Funcionario? funcionario}) async {
  final nome = TextEditingController(text: funcionario?.nome ?? '');
  final tel = TextEditingController(text: funcionario?.telefone ?? '');
  final chave = GlobalKey<FormState>();
  var salvando = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text(funcionario == null ? 'Novo funcionário' : 'Editar funcionário'),
        content: SizedBox(
          width: 400,
          child: Form(
            key: chave,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: nome,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nome'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Informe o nome' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: tel,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(11),
                ],
                decoration: const InputDecoration(
                  labelText: 'Telefone com DDD',
                  hintText: '11912345678',
                  helperText: 'Este número é o PIN de acesso do funcionário.',
                ),
                validator: (v) {
                  final d = soDigitos(v ?? '');
                  return d.length < 10 || d.length > 11 ? 'Telefone inválido' : null;
                },
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: salvando
                ? null
                : () async {
                    if (!chave.currentState!.validate()) return;
                    setLocal(() => salvando = true);
                    final ok = await executar(
                      ctx,
                      () => funcionario == null
                          ? repo.criarFuncionario(nome: nome.text, telefone: tel.text)
                          : repo.editarFuncionario(funcionario,
                              nome: nome.text, telefone: tel.text),
                      sucesso: 'Funcionário salvo',
                    );
                    if (!ctx.mounted) return;
                    setLocal(() => salvando = false);
                    if (ok) Navigator.pop(ctx);
                  },
            child: salvando
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Salvar'),
          ),
        ],
      ),
    ),
  );
}

class FuncionarioDetalheTela extends StatefulWidget {
  final String funcionarioId;
  const FuncionarioDetalheTela({super.key, required this.funcionarioId});
  @override
  State<FuncionarioDetalheTela> createState() => _FuncionarioDetalheTelaState();
}

class _FuncionarioDetalheTelaState extends State<FuncionarioDetalheTela> {
  late final Stream<Funcionario?> _func = repo.funcionario(widget.funcionarioId);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Funcionario?>(
      stream: _func,
      builder: (context, s) {
        final f = s.data;
        return Scaffold(
          appBar: AppBar(
            title: Text(f?.nome ?? 'Funcionário'),
            actions: [
              if (f != null) ...[
                IconButton(
                  tooltip: 'Editar',
                  icon: const Icon(Icons.edit),
                  onPressed: () => abrirFormFuncionario(context, funcionario: f),
                ),
                PopupMenuButton<String>(
                  onSelected: (op) async {
                    if (op == 'ativo') {
                      final ok = await confirmar(
                        context,
                        titulo: f.ativo ? 'Desativar funcionário?' : 'Reativar funcionário?',
                        mensagem: f.ativo
                            ? '${f.nome} não vai mais conseguir entrar nem receber vendas. '
                                'O histórico e a dívida continuam guardados.'
                            : '${f.nome} volta a poder entrar com o PIN de acesso.',
                      );
                      if (ok && context.mounted) {
                        await executar(context, () => repo.alterarAtivoFuncionario(f, !f.ativo));
                      }
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                        value: 'ativo', child: Text(f.ativo ? 'Desativar' : 'Reativar')),
                  ],
                ),
              ],
            ],
          ),
          body: f == null
              ? (s.connectionState == ConnectionState.waiting
                  ? const Carregando()
                  : const Mensagem('Funcionário não encontrado.'))
              : LimiteLargura(
                  largura: 900,
                  child: Column(children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Row(children: [
                        Expanded(
                          child: Text('PIN de acesso: ${telefoneFormatado(f.telefone)}',
                              style: const TextStyle(color: Colors.black54)),
                        ),
                      ]),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Row(children: [
                        Expanded(
                          child: FilledButton.icon(
                            icon: const Icon(Icons.add_shopping_cart),
                            label: const Text('Nova venda'),
                            onPressed: f.ativo
                                ? () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => NovaVendaTela(funcionarioId: f.id)))
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            icon: const Icon(Icons.payments_outlined),
                            label: const Text('Pagamento'),
                            onPressed: f.saldoCentavos > 0
                                ? () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => NovoPagamentoTela(funcionarioId: f.id)))
                                : null,
                          ),
                        ),
                      ]),
                    ),
                    Expanded(
                      child: ExtratoFuncionario(funcionarioId: f.id, modoAdmin: true),
                    ),
                  ]),
                ),
        );
      },
    );
  }
}
