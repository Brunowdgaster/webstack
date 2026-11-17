#!/usr/bin/env node
// view.js — a implementação de referência da view, em JavaScript puro.
//
//     node js/view.js dados/orcamento.json
//     node js/view.js --gravar
//
// ## Por que JavaScript é a referência
//
// Pelo mesmo motivo que o C é no `p01-metal-vm`, o Pascal no `p14-first-code`
// e o COBOL no `p13-legacy-bridge`: é a implementação **sem camada
// intermediária**. Não há transpilação, não há tipos a conferir, não há
// framework. O que está escrito é o que roda.
//
// As outras implementações são conferidas contra esta, e quando uma divergir,
// a dúvida é sobre ela — não sobre a referência.
//
// ## As duas funções que fazem este projeto existir
//
// `escapa` e `moeda` estão escritas à mão, e isso é a decisão central do
// projeto. Cada linguagem tem equivalentes na biblioteca padrão, e eles **não
// concordam entre si** — ver `CONTRATO.md`.
//
// A biblioteca resolve "escapar"; o contrato precisa de "escapar **assim**".

'use strict';

const fs = require('fs');
const path = require('path');

const RAIZ = path.dirname(__dirname);

// ---------------------------------------------------------------------------
// O escape de HTML, caractere por caractere.
//
// A ordem IMPORTA: o `&` tem de ser substituído PRIMEIRO. Se `<` virasse
// `&lt;` antes, o `&` dessa própria entidade seria escapado depois e o
// resultado seria `&amp;lt;`.
//
// É o bug clássico de escape escrito à mão, e a razão pela qual a função
// percorre a string uma vez com um mapa, em vez de fazer cinco `replace`
// encadeados.
// ---------------------------------------------------------------------------

const MAPA = {
  '&': '&amp;',
  '<': '&lt;',
  '>': '&gt;',
  '"': '&quot;',
  // `&#39;` e NAO `&#039;`. O `htmlspecialchars` do PHP escreve com zero a
  // esquerda, e o `CGI.escapeHTML` do Ruby sem -- dois textos diferentes para
  // a mesma entidade, que o navegador renderiza igual. Num projeto que
  // compara byte a byte, isso e divergencia, e o contrato escolhe esta forma.
  "'": '&#39;',
};

function escapa(s) {
  let fora = '';
  for (const c of s) {
    fora += MAPA[c] !== undefined ? MAPA[c] : c;
  }
  return fora;
}

// ---------------------------------------------------------------------------
// A formatação de dinheiro, a partir de centavos INTEIROS.
//
// Nenhuma biblioteca: `Intl.NumberFormat` resolveria em uma linha e daria
// resultado diferente do `number_format` do PHP e do `'%.2f' %` do Ruby --
// separador, posição do símbolo e arredondamento.
//
// E o valor nunca passa por ponto flutuante. `Math.trunc(c / 100)` sobre um
// inteiro é exato em JavaScript até 2^53, o que cobre qualquer orçamento.
// ---------------------------------------------------------------------------

function milhar(n) {
  // Insere `.` a cada tres digitos, da direita para a esquerda.
  //
  // Escrito com indices em vez de regex porque a regex equivalente
  // (/\B(?=(\d{3})+(?!\d))/g) e identica em JS, PHP e Ruby mas NAO em
  // CoffeeScript compilado nem nas demais -- e uma dependencia de motor de
  // regex onde o contrato precisa de aritmetica.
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

function moeda(centavos) {
  const negativo = centavos < 0;
  const abs = Math.abs(centavos);
  const inteiro = Math.trunc(abs / 100);
  const resto = abs % 100;
  const texto = milhar(inteiro) + ',' + String(resto).padStart(2, '0');
  return negativo ? '-' + texto : texto;
}

// ---------------------------------------------------------------------------
// A view.
//
// Concatenação de string, e não template literal com interpolação de várias
// linhas. O template literal preservaria a indentação do CÓDIGO dentro da
// string, e a saída dependeria de como o arquivo está formatado -- que é
// exatamente o tipo de acoplamento que quebra a comparação quando alguém
// reindenta.
// ---------------------------------------------------------------------------

function renderiza(dados) {
  const linhas = [];

  linhas.push('<table class="orcamento">');
  linhas.push('  <caption>' + escapa(dados.titulo) + '</caption>');
  linhas.push('  <thead>');
  linhas.push('    <tr><th>item</th><th>categoria</th><th>valor</th></tr>');
  linhas.push('  </thead>');
  linhas.push('  <tbody>');

  const porCategoria = new Map();
  let total = 0;

  for (const l of dados.linhas) {
    linhas.push(
      '    <tr class="' + escapa(l.categoria) + '">' +
      '<td>' + escapa(l.item) + '</td>' +
      '<td>' + escapa(l.categoria) + '</td>' +
      '<td class="valor">' + moeda(l.centavos) + '</td>' +
      '</tr>'
    );

    // `Map` com insercao em ordem: a ordem das categorias no rodape e a de
    // PRIMEIRA APARICAO no arquivo, e nao alfabetica. Ordenar exigiria
    // decidir qual collation, e `sort` de texto difere entre linguagens --
    // `Café` antes ou depois de `Cafe` depende da locale.
    porCategoria.set(l.categoria,
      (porCategoria.get(l.categoria) || 0) + l.centavos);
    total += l.centavos;
  }

  linhas.push('  </tbody>');
  linhas.push('  <tfoot>');

  for (const [cat, soma] of porCategoria) {
    linhas.push(
      '    <tr class="subtotal"><td colspan="2">subtotal ' + escapa(cat) +
      '</td><td class="valor">' + moeda(soma) + '</td></tr>'
    );
  }

  linhas.push(
    '    <tr class="total"><td colspan="2">total</td>' +
    '<td class="valor">' + moeda(total) + '</td></tr>'
  );
  linhas.push('  </tfoot>');
  linhas.push('</table>');

  // `\n` explicito e quebra final: o arquivo termina com uma linha vazia,
  // como todo arquivo de texto POSIX. Sem isso, `cmp` acusa diferenca de um
  // byte contra qualquer implementacao que use `writeln`.
  return linhas.join('\n') + '\n';
}

// ---------------------------------------------------------------------------

function main() {
  const args = process.argv.slice(2);
  const gravar = args.includes('--gravar');
  const entrada = args.find((a) => !a.startsWith('--')) ||
                  path.join(RAIZ, 'dados', 'orcamento.json');

  if (!fs.existsSync(entrada)) {
    process.stderr.write('nao achei ' + entrada + '\n');
    return 66;
  }

  const dados = JSON.parse(fs.readFileSync(entrada, 'utf8'));

  if (!dados.linhas || dados.linhas.length === 0) {
    // Falha ALTO. Uma view que renderiza tabela vazia sem reclamar esconde
    // dado faltando, e o relatorio sai plausivel e errado.
    process.stderr.write('o orcamento nao tem linhas\n');
    return 65;
  }

  const html = renderiza(dados);

  if (gravar) {
    const destino = path.join(RAIZ, 'dados', 'esperado', 'view.html');
    fs.writeFileSync(destino, html, 'utf8');
    process.stderr.write('gravado: dados/esperado/view.html\n');
    return 0;
  }

  process.stdout.write(html);
  return 0;
}

process.exitCode = main();
