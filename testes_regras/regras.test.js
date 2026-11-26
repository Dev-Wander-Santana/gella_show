// Testes das regras de segurança no Firestore Emulator.
// Para cada coleção e perfil há pelo menos um caso PERMITIDO e um NEGADO.
//
// Rodar (precisa de Java 11+ e do Firebase CLI):
//   cd testes_regras
//   npm install
//   npm test

const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');
const {
  doc, getDoc, setDoc, updateDoc, deleteDoc, collection, getDocs, query, where,
  serverTimestamp, Timestamp, increment,
} = require('firebase/firestore');

let env;

const admin = () => env.authenticatedContext('admin', { email_verified: true }).firestore();
const adminSemVerificar = () => env.authenticatedContext('admin', { email_verified: false }).firestore();
const f1 = () => env.authenticatedContext('f1').firestore();
const anonimo = () => env.unauthenticatedContext().firestore();

const agora = Timestamp.fromDate(new Date('2026-11-20T10:00:00Z'));

function venda(funcionarioId, extra = {}) {
  return {
    funcionarioId,
    funcionarioNome: 'Teste',
    data: agora,
    itens: [{ produtoId: 'manga', nome: 'Manga', precoCentavos: 400, qtd: 3, qtdPaga: 0 }],
    totalCentavos: 1200,
    pagoCentavos: 0,
    unidades: 3,
    quitada: false,
    status: 'aberta',
    ...extra,
  };
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-gella-show',
    firestore: {
      rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'admins/admin'), { nome: 'Dona' });
    const func = (nome, saldo) => ({
      nome, telefone: '11912345678', email: `${nome}@gellashow.app`,
      compradoCentavos: saldo, pagoCentavos: 0, saldoCentavos: saldo, unidadesPendentes: saldo / 400,
      ativo: true, criadoEm: agora,
    });
    await setDoc(doc(db, 'funcionarios/f1'), func('f1', 1200));
    await setDoc(doc(db, 'funcionarios/f2'), { ...func('f2', 0), telefone: '11988887777' });
    await setDoc(doc(db, 'acessos/11912345678'), { email: 'f1@gellashow.app', funcionarioId: 'f1' });
    await setDoc(doc(db, 'produtos/manga'), {
      nome: 'Manga', categoria: 'Fruta de Verdade', precoCentavos: 400, estoque: 10, ativo: true, ordem: 1, criadoEm: agora,
    });
    await setDoc(doc(db, 'vendas/v1'), { ...venda('f1'), criadoEm: agora });
    await setDoc(doc(db, 'vendas/v2'), { ...venda('f2'), criadoEm: agora });
    await setDoc(doc(db, 'vendas/paga'), {
      ...venda('f1', { pagoCentavos: 400, status: 'parcial' }), criadoEm: agora,
    });
    await setDoc(doc(db, 'pagamentos/p1'), {
      funcionarioId: 'f1', funcionarioNome: 'f1', data: agora, criadoEm: agora, obs: '',
      itens: [{ vendaId: 'paga', indice: 0, produtoId: 'manga', nome: 'Manga', precoCentavos: 400, qtd: 1 }],
      totalCentavos: 400, unidades: 1,
    });
    await setDoc(doc(db, 'atividades/a1'), {
      uid: 'admin', acao: 'login', entidade: 'sessao', entidadeId: '', detalhe: '', data: agora,
    });
    await setDoc(doc(db, 'consentimentos/f1'), {
      analytics: false, crashlytics: false, versaoPolitica: '1.0', aceitoEm: agora, atualizadoEm: agora,
    });
  });
});

after(async () => env.cleanup());

describe('admins (perfis)', () => {
  it('PERMITE: usuário consultar o próprio documento de perfil', () =>
    assertSucceeds(getDoc(doc(f1(), 'admins/f1'))));
  it('NEGA: funcionário se promover a administrador', () =>
    assertFails(setDoc(doc(f1(), 'admins/f1'), { nome: 'hacker' })));
  it('NEGA: admin listar a coleção de admins', () =>
    assertFails(getDocs(collection(admin(), 'admins'))));
});

describe('acessos (login por PIN)', () => {
  it('PERMITE: consultar um telefone exato sem login', () =>
    assertSucceeds(getDoc(doc(anonimo(), 'acessos/11912345678'))));
  it('NEGA: listar todos os telefones sem login', () =>
    assertFails(getDocs(collection(anonimo(), 'acessos'))));
  it('NEGA: funcionário criar acesso', () =>
    assertFails(setDoc(doc(f1(), 'acessos/11900000000'), { email: 'x', funcionarioId: 'f1' })));
});

describe('produtos', () => {
  it('PERMITE: funcionário ler produtos', () => assertSucceeds(getDoc(doc(f1(), 'produtos/manga'))));
  it('NEGA: funcionário alterar produto', () =>
    assertFails(updateDoc(doc(f1(), 'produtos/manga'), { precoCentavos: 1 })));
  it('PERMITE: admin cadastrar produto válido', () =>
    assertSucceeds(setDoc(doc(admin(), 'produtos/novo'), {
      nome: 'Uva', categoria: 'Fruta', precoCentavos: 400, estoque: 0, ativo: true, ordem: 2, criadoEm: serverTimestamp(),
    })));
  it('NEGA: admin cadastrar produto com preço negativo', () =>
    assertFails(setDoc(doc(admin(), 'produtos/novo'), {
      nome: 'Uva', categoria: 'Fruta', precoCentavos: -1, estoque: 0, ativo: true, ordem: 2, criadoEm: serverTimestamp(),
    })));
  it('NEGA: estoque negativo', () =>
    assertFails(updateDoc(doc(admin(), 'produtos/manga'), { estoque: increment(-11) })));
  it('NEGA: admin com e-mail NÃO verificado', () =>
    assertFails(updateDoc(doc(adminSemVerificar(), 'produtos/manga'), { estoque: increment(1) })));
  it('NEGA: apagar produto (deve ser desativado)', () =>
    assertFails(deleteDoc(doc(admin(), 'produtos/manga'))));
});

describe('funcionarios', () => {
  it('PERMITE: funcionário ler o próprio cadastro', () =>
    assertSucceeds(getDoc(doc(f1(), 'funcionarios/f1'))));
  it('NEGA: funcionário ler o cadastro de outro', () =>
    assertFails(getDoc(doc(f1(), 'funcionarios/f2'))));
  it('NEGA: funcionário zerar a própria dívida', () =>
    assertFails(updateDoc(doc(f1(), 'funcionarios/f1'), { saldoCentavos: 0 })));
  it('NEGA: admin deixar saldo incoerente', () =>
    assertFails(updateDoc(doc(admin(), 'funcionarios/f1'), { saldoCentavos: 1 })));
  it('PERMITE: admin registrar compra mantendo o saldo coerente', () =>
    assertSucceeds(updateDoc(doc(admin(), 'funcionarios/f1'), {
      compradoCentavos: increment(400), saldoCentavos: increment(400), unidadesPendentes: increment(1),
    })));
  it('NEGA: funcionário com dívida excluir a conta', () =>
    assertFails(deleteDoc(doc(f1(), 'funcionarios/f1'))));
});

describe('vendas (ciclo de vida)', () => {
  it('PERMITE: funcionário ler a própria venda', () => assertSucceeds(getDoc(doc(f1(), 'vendas/v1'))));
  it('NEGA: funcionário ler venda de outro', () => assertFails(getDoc(doc(f1(), 'vendas/v2'))));
  it('PERMITE: funcionário consultar só as próprias vendas', () =>
    assertSucceeds(getDocs(query(collection(f1(), 'vendas'), where('funcionarioId', '==', 'f1')))));
  it('NEGA: funcionário consultar todas as vendas', () =>
    assertFails(getDocs(collection(f1(), 'vendas'))));
  it('PERMITE: admin lançar venda nova "em aberto"', () =>
    assertSucceeds(setDoc(doc(admin(), 'vendas/nova'), { ...venda('f1'), criadoEm: serverTimestamp() })));
  it('NEGA: venda nascer como "quitada"', () =>
    assertFails(setDoc(doc(admin(), 'vendas/nova'), {
      ...venda('f1', { pagoCentavos: 1200, status: 'quitada', quitada: true }), criadoEm: serverTimestamp(),
    })));
  it('NEGA: status incoerente com o valor pago', () =>
    assertFails(updateDoc(doc(admin(), 'vendas/v1'), { status: 'quitada', quitada: true })));
  it('NEGA: alterar o valor de venda que já tem pagamento', () =>
    assertFails(updateDoc(doc(admin(), 'vendas/paga'), { totalCentavos: 2000 })));
  it('NEGA: admin excluir venda com pagamento', () =>
    assertFails(deleteDoc(doc(admin(), 'vendas/paga'))));
  it('PERMITE: admin excluir venda sem pagamento', () =>
    assertSucceeds(deleteDoc(doc(admin(), 'vendas/v1'))));
  it('NEGA: funcionário lançar venda', () =>
    assertFails(setDoc(doc(f1(), 'vendas/nova'), { ...venda('f1'), criadoEm: serverTimestamp() })));
});

describe('pagamentos', () => {
  it('PERMITE: funcionário ler o próprio pagamento', () =>
    assertSucceeds(getDoc(doc(f1(), 'pagamentos/p1'))));
  it('NEGA: funcionário registrar pagamento', () =>
    assertFails(setDoc(doc(f1(), 'pagamentos/novo'), { funcionarioId: 'f1', totalCentavos: 400 })));
  it('NEGA: alterar um pagamento (só excluir e lançar de novo)', () =>
    assertFails(updateDoc(doc(admin(), 'pagamentos/p1'), { totalCentavos: 1 })));
  it('PERMITE: admin excluir pagamento', () => assertSucceeds(deleteDoc(doc(admin(), 'pagamentos/p1'))));
});

describe('atividades (registro imutável)', () => {
  const log = (uid) => ({ uid, acao: 'login', entidade: 'sessao', entidadeId: '', detalhe: 'pin', data: serverTimestamp() });
  it('PERMITE: usuário registrar a própria ação com hora do servidor', () =>
    assertSucceeds(setDoc(doc(f1(), 'atividades/novo'), log('f1'))));
  it('NEGA: registrar ação em nome de outro usuário', () =>
    assertFails(setDoc(doc(f1(), 'atividades/novo'), log('admin'))));
  it('NEGA: data informada pelo aparelho', () =>
    assertFails(setDoc(doc(f1(), 'atividades/novo'), { ...log('f1'), data: agora })));
  it('NEGA: admin alterar registro', () =>
    assertFails(updateDoc(doc(admin(), 'atividades/a1'), { acao: 'outra' })));
  it('NEGA: admin apagar registro', () => assertFails(deleteDoc(doc(admin(), 'atividades/a1'))));
  it('PERMITE: admin ler registros', () => assertSucceeds(getDoc(doc(admin(), 'atividades/a1'))));
  it('NEGA: funcionário ler registros', () => assertFails(getDoc(doc(f1(), 'atividades/a1'))));
});

describe('consentimentos (LGPD)', () => {
  const f2 = () => env.authenticatedContext('f2').firestore();
  it('PERMITE: usuário registrar o próprio consentimento', () =>
    assertSucceeds(setDoc(doc(f2(), 'consentimentos/f2'), {
      analytics: true, crashlytics: false, versaoPolitica: '1.0',
      aceitoEm: serverTimestamp(), atualizadoEm: serverTimestamp(),
    })));
  it('NEGA: gravar consentimento de outra pessoa', () =>
    assertFails(setDoc(doc(f1(), 'consentimentos/f2'), {
      analytics: true, crashlytics: true, versaoPolitica: '1.0',
      aceitoEm: serverTimestamp(), atualizadoEm: serverTimestamp(),
    })));
  it('PERMITE: revogar (atualizar) mantendo a data do aceite', () =>
    assertSucceeds(updateDoc(doc(f1(), 'consentimentos/f1'), { analytics: false, atualizadoEm: serverTimestamp() })));
  it('NEGA: alterar a data do aceite original', () =>
    assertFails(updateDoc(doc(f1(), 'consentimentos/f1'), { aceitoEm: serverTimestamp(), atualizadoEm: serverTimestamp() })));
});
