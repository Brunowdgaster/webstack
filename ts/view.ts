// view.ts — a mesma view, em TypeScript. O front-end principal.
//
//     tsc -p ts && node ts/build/view.js
//
// ## Por que TypeScript, e o que ele acrescenta de concreto
//
// O plano deste projeto diz que TS/React "precisa estar lá e ser excelente",
// porque é o mainstream. Verdade — e num projeto que compara linguagens isso
// não basta como justificativa.
//
// O que ele acrescenta aqui é mensurável: `ts/tipos_pegam.ts.erro` é um
// arquivo com quatro bugs que o JavaScript aceitaria em silêncio, e a suíte
// verifica que o `tsc` **recusa cada um**, com o código de erro.
//
// Essa é a diferença entre "TypeScript é bom" e "TypeScript pega isto":
//
//     TS2322  centavos recebendo string
//     TS2561  propriedade escrita errado (`categoira`), com sugestão do nome
//     TS2345  argumento na ordem trocada
//     TS18048 campo possivelmente undefined usado sem checar
//
// Os quatro códigos foram MEDIDOS compilando o arquivo, e não supostos: a
// primeira versão deste comentário dizia `TS2551`, que é o código para
// propriedade inexistente em ACESSO. Para excesso de propriedade em literal
// de objeto o código é `TS2561`, e ele vem com a sugestão do nome certo.
//
// ## E o que ele NÃO acrescenta
//
// A saída é byte a byte idêntica à do JavaScript, e tem de ser. Tipo não muda
// o que o programa faz — ele muda o que o programa **pode** fazer antes de
// rodar. Esperar que a saída melhore seria entender errado o que o tipo é.

// ---------------------------------------------------------------------------
// Os tipos do domínio.
//
// `Centavos` como tipo nomeado em vez de `number` cru: é um *branded type*
// barato, e o nome documenta a unidade no lugar onde o erro acontece. Um
// `number` chamado `valor` aceita reais, centavos e milhares de reais com o
// mesmo tipo.
// ---------------------------------------------------------------------------

type Centavos = number;

type Categoria = 'fixo' | 'variavel';

interface Linha {
  readonly item: string;
  readonly categoria: Categoria;
  readonly centavos: Centavos;
}

interface Orcamento {
  readonly titulo: string;
  readonly linhas: readonly Linha[];
}

// `as const` no mapa, e `Record<string, string>` na assinatura: o tipo do
// mapa é inferido com as chaves literais, então `MAPA['x']` é erro de
// compilação em vez de `undefined` em tempo de execução.
const MAPA = {
  '&': '&amp;',
  '<': '&lt;',
  '>': '&gt;',
  '"': '&quot;',
  "'": '&#39;',
} as const;

type Escapavel = keyof typeof MAPA;

function escapavel(c: string): c is Escapavel {
  return c in MAPA;
}

function escapa(s: string): string {
  let fora = '';
  for (const c of s) {
    fora += escapavel(c) ? MAPA[c] : c;
  }
  return fora;
}

function milhar(n: number): string {
  const s = String(n);
  let fora = '';
  for (let i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 === 0) {
      fora += '.';
    }
    fora += s[i];
  }
  return fora;
}

function moeda(centavos: Centavos): string {
  const negativo = centavos < 0;
  const abs = Math.abs(centavos);
  const texto =
    milhar(Math.trunc(abs / 100)) + ',' + String(abs % 100).padStart(2, '0');
  return negativo ? '-' + texto : texto;
}

export function renderiza(dados: Orcamento): string {
  const linhas: string[] = [];

  linhas.push('<table class="orcamento">');
  linhas.push('  <caption>' + escapa(dados.titulo) + '</caption>');
  linhas.push('  <thead>');
  linhas.push('    <tr><th>item</th><th>categoria</th><th>valor</th></tr>');
  linhas.push('  </thead>');
  linhas.push('  <tbody>');

  // `Map<Categoria, Centavos>`: as duas pontas tipadas. Um `Map<string,
  // number>` aceitaria qualquer chave, e o erro de digitar 'fixos' só
  // apareceria no rodapé da tabela, em produção.
  const porCategoria = new Map<Categoria, Centavos>();
  let total: Centavos = 0;

  for (const l of dados.linhas) {
    linhas.push(
      '    <tr class="' +
        escapa(l.categoria) +
        '"><td>' +
        escapa(l.item) +
        '</td><td>' +
        escapa(l.categoria) +
        '</td><td class="valor">' +
        moeda(l.centavos) +
        '</td></tr>',
    );

    porCategoria.set(
      l.categoria,
      (porCategoria.get(l.categoria) ?? 0) + l.centavos,
    );
    total += l.centavos;
  }

  linhas.push('  </tbody>');
  linhas.push('  <tfoot>');

  for (const [cat, soma] of porCategoria) {
    linhas.push(
      '    <tr class="subtotal"><td colspan="2">subtotal ' +
        escapa(cat) +
        '</td><td class="valor">' +
        moeda(soma) +
        '</td></tr>',
    );
  }

  linhas.push(
    '    <tr class="total"><td colspan="2">total</td><td class="valor">' +
      moeda(total) +
      '</td></tr>',
  );
  linhas.push('  </tfoot>');
  linhas.push('</table>');

  return linhas.join('\n') + '\n';
}

// ---------------------------------------------------------------------------

import * as fs from 'node:fs';
import * as path from 'node:path';

function main(): number {
  const args = process.argv.slice(2);
  // `path.dirname` duas vezes: de `ts/build/` para a raiz do projeto. O
  // arquivo compilado mora um nível mais fundo que o fonte, e assumir
  // `__dirname` como `ts/` daria caminho errado -- o tipo de bug que só
  // aparece depois de compilar.
  const raiz = path.dirname(path.dirname(__dirname));
  const entrada =
    args.find((a) => !a.startsWith('--')) ??
    path.join(raiz, 'dados', 'orcamento.json');

  if (!fs.existsSync(entrada)) {
    process.stderr.write(`nao achei ${entrada}\n`);
    return 66;
  }

  // `as Orcamento` é uma AFIRMAÇÃO, e não uma verificação: `JSON.parse`
  // devolve `any`, e o TypeScript acredita no que se afirma. É o limite
  // honesto do sistema de tipos -- ele protege o código, não a fronteira de
  // entrada.
  //
  // Validar de verdade exigiria um validador em tempo de execução (Zod, io-ts)
  // ou o esquema GraphQL deste projeto. O `graphql/esquema.graphql` existe
  // para isso, e a nota está aqui para o limite ficar declarado em vez de
  // escondido.
  const dados = JSON.parse(fs.readFileSync(entrada, 'utf8')) as Orcamento;

  if (!dados.linhas || dados.linhas.length === 0) {
    process.stderr.write('o orcamento nao tem linhas\n');
    return 65;
  }

  process.stdout.write(renderiza(dados));
  return 0;
}

process.exitCode = main();
