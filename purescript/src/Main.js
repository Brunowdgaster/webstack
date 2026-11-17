// Main.js — a fronteira do PureScript com o mundo.
//
// ## O que este arquivo é
//
// O `foreign import` do PureScript espera um módulo JavaScript com os mesmos
// nomes, e **é aqui que a garantia de tipos termina**. A assinatura que o
// `.purs` declara é a que o compilador acredita: se `leArquivo` devolvesse
// `null`, o tipo `String` estaria mentindo e nada avisaria.
//
// É o mesmo limite do `as Orcamento` no TypeScript e do `port` no Elm — com
// uma diferença que importa: no Elm, o decodificador **obriga** a tratar a
// falha. Aqui, obriga quem escreve este arquivo a não mentir.
//
// Por isso `decodificaOrcamento` recebe os construtores `Left` e `Right` do
// PureScript e devolve um `Either` de verdade, em vez de lançar exceção: a
// falha atravessa a fronteira como VALOR, e o `case` do lado PureScript tem
// de tratá-la.

import fs from 'node:fs';
import path from 'node:path';

export const leArquivo = (caminho) => () => fs.readFileSync(caminho, 'utf8');

export const caminhoPadrao = () => {
  const args = process.argv.slice(2);
  const livre = args.find((a) => !a.startsWith('--'));
  if (livre) return livre;
  // De `purescript/output/Main/` de volta para a raiz do projeto.
  return path.join(process.cwd(), '..', 'dados', 'orcamento.json');
};

// `process.stdout.write`, e não `console.log`: o segundo acrescenta `\n`.
export const escreve = (texto) => () => {
  process.stdout.write(texto);
};

export const decodificaOrcamento =
  (texto) => (Left) => (Right) => (Fixo) => (Variavel) => () => {
  let bruto;
  try {
    bruto = JSON.parse(texto);
  } catch (e) {
    return Left('JSON invalido: ' + e.message);
  }

  if (typeof bruto.titulo !== 'string') {
    return Left('titulo ausente ou nao e texto');
  }
  if (!Array.isArray(bruto.linhas)) {
    return Left('linhas ausente ou nao e lista');
  }

  const linhas = [];
  for (let i = 0; i < bruto.linhas.length; i++) {
    const l = bruto.linhas[i];

    if (typeof l.item !== 'string') {
      return Left(`linha ${i}: item nao e texto`);
    }
    if (!Number.isInteger(l.centavos)) {
      return Left(`linha ${i}: centavos nao e inteiro`);
    }

    // A categoria vira o construtor do PureScript. Um valor desconhecido é
    // ERRO, e não um padrão silencioso -- a mesma decisão que o decodificador
    // do Elm toma, e pelo mesmo motivo: cair num padrão aceitaria dado
    // inválido e o relatório sairia plausível e errado.
    // Os construtores vêm de FORA, passados pelo PureScript.
    //
    // Fabricá-los aqui como `{ tag: 'Fixo' }` compila e QUEBRA EM EXECUÇÃO:
    // o PureScript representa construtor nulário como um singleton próprio, e
    // o `case` do outro lado não reconhece um objeto anônimo. O erro é
    // `Failed pattern match`, e ele aparece longe da causa.
    let categoria;
    if (l.categoria === 'fixo') {
      categoria = Fixo;
    } else if (l.categoria === 'variavel') {
      categoria = Variavel;
    } else {
      return Left(`linha ${i}: categoria desconhecida: ${l.categoria}`);
    }

    linhas.push({ item: l.item, categoria, centavos: l.centavos });
  }

  return Right({ titulo: bruto.titulo, linhas });
};
