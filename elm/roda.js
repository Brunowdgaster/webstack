#!/usr/bin/env node
// roda.js — o harness que roda o programa Elm fora do navegador.
//
//     node elm/roda.js
//
// ## O que este arquivo é, e o que ele NÃO é
//
// Ele é a camada mínima entre o Elm e o sistema operacional. O Elm não tem
// acesso a arquivo nem a stdout — por construção, não por falta. Toda
// comunicação com o mundo passa por `flags` (entrada) e `ports` (saída), e
// este arquivo é o outro lado dessas duas.
//
// E é por isso que a garantia do Elm vale: **o código Elm não pode fazer nada
// que não esteja declarado no tipo.** Um programa que não declara port não
// escreve em lugar nenhum, e o compilador sabe disso.
//
// O custo é este arquivo. Em PureScript, que tem `Effect`, ele não existe —
// e a comparação entre as duas abordagens está no README.
//
// ## `app.ports.falha.subscribe` antes de `emite`
//
// A ordem importa: o `init` do Elm roda assim que `Elm.View.init` é chamado, e
// os comandos são despachados imediatamente. Assinar depois perderia a
// mensagem.
//
// É o tipo de detalhe que só aparece quando o programa falha na primeira
// execução e produz saída vazia — o modo de falha que esta suíte persegue em
// todos os projetos.

'use strict';

const fs = require('fs');
const path = require('path');

const RAIZ = path.dirname(__dirname);

const compilado = path.join(__dirname, 'build', 'elm.js');
if (!fs.existsSync(compilado)) {
  process.stderr.write(
    'nao achei elm/build/elm.js -- rode:\n' +
      '  (cd elm && elm make src/View.elm --optimize --output=build/elm.js)\n',
  );
  process.exitCode = 69;
  return;
}

// O Elm compilado define `this.Elm` no escopo do módulo. Em Node, `this` no
// topo de um CommonJS é `module.exports`, então o require devolve o objeto.
const { Elm } = require(compilado);

const args = process.argv.slice(2);
const entrada =
  args.find((a) => !a.startsWith('--')) ||
  path.join(RAIZ, 'dados', 'orcamento.json');

if (!fs.existsSync(entrada)) {
  process.stderr.write(`nao achei ${entrada}\n`);
  process.exitCode = 66;
  return;
}

const dados = JSON.parse(fs.readFileSync(entrada, 'utf8'));

// As flags vão como JSON cru. O Elm as recebe como `Json.Decode.Value` e
// DECODIFICA -- é o ponto em que a garantia encontra o mundo, e o
// decodificador pode falhar.
const app = Elm.View.init({ flags: dados });

let recebeu = false;

app.ports.falha.subscribe((mensagem) => {
  recebeu = true;
  process.stderr.write(mensagem + '\n');
  process.exitCode = 65;
});

app.ports.emite.subscribe((html) => {
  recebeu = true;
  process.stdout.write(html);
  process.exitCode = 0;
});

// Falha ALTO se nenhuma porta falou.
//
// Sem isto, um programa Elm que não emitisse nada sairia com código 0 e saída
// vazia -- e a suíte acusaria "divergiu" em vez de "o programa não rodou". É
// o modo de falha mais recorrente deste portfólio.
process.on('beforeExit', () => {
  if (!recebeu) {
    process.stderr.write('o programa Elm nao emitiu em nenhuma porta\n');
    process.exitCode = 70;
  }
});
