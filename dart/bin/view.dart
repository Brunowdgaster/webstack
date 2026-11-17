// view.dart — a mesma view, em Dart. A quarta via de front-end.
//
//     ~/dart/dart-sdk/bin/dart run dart/bin/view.dart
//
// ## Por que Dart está neste projeto
//
// Porque ele é a quarta resposta para a mesma pergunta — "como escrever
// front-end com tipos" — e a única das quatro que **não compila para
// JavaScript por natureza**.
//
// | | compila para | tipos |
// |---|---|---|
// | TypeScript | JS, apagando os tipos | estruturais, em compilação |
// | Elm | JS, com runtime próprio | nominais, união fechada |
// | PureScript | JS, com runtime próprio | nominais, classes de tipo |
// | **Dart** | **JS, Wasm, ARM ou x64 nativo** | nominais, com `sound null safety` |
//
// Dart é a única que roda sem navegador **e** sem Node: este arquivo executa
// numa VM própria, e o mesmo código compila para Wasm, para JavaScript (via
// `dart compile js`) e para binário nativo.
//
// É a aposta do Flutter, e ela explica a linguagem: Dart não foi feita para
// ser melhor que JavaScript no navegador — foi feita para o mesmo código
// rodar em quatro lugares.
//
// ## `sound null safety`, e o que "sound" significa
//
// Desde a versão 2.12, `String` **não pode** ser nulo, e `String?` pode. O
// adjetivo "sound" (sólido) é técnico e vale explicar: o compilador pode
// CONFIAR na ausência de nulo para otimizar, porque não há escapatória em
// tempo de execução.
//
// Compare com o TypeScript, cujo `strictNullChecks` é apagado na compilação:
// um `as` ou um `any` fura a garantia, e o JavaScript gerado não sabe de
// nada. É a mesma diferença que `ts/view.ts` declara sobre o `as Orcamento`.
//
// Em Dart, o equivalente do `as` é `!`, e ele lança exceção em vez de mentir.

import 'dart:convert';
import 'dart:io';

// ---------------------------------------------------------------------------
// O domínio.
//
// `enum` do Dart é uma união fechada de verdade: o `switch` abaixo não
// compila se faltar um valor, igual ao `case` do Elm.
// ---------------------------------------------------------------------------

enum Categoria {
  fixo,
  variavel;

  /// Converte do texto do JSON, com falha EXPLÍCITA.
  ///
  /// `values.byName` lançaria `ArgumentError` com mensagem genérica. Este
  /// construtor devolve a mensagem com o valor recebido — a mesma decisão do
  /// decodificador do Elm e do FFI do PureScript neste projeto.
  static Categoria? deTexto(String s) => switch (s) {
        'fixo' => Categoria.fixo,
        'variavel' => Categoria.variavel,
        _ => null,
      };
}

class Linha {
  final String item;
  final Categoria categoria;
  final int centavos;

  const Linha({
    required this.item,
    required this.categoria,
    required this.centavos,
  });
}

class Orcamento {
  final String titulo;
  final List<Linha> linhas;

  const Orcamento({required this.titulo, required this.linhas});
}

// ---------------------------------------------------------------------------
// Escape e moeda, à mão, como em todas as outras implementações.
// ---------------------------------------------------------------------------

const Map<String, String> _mapaEscape = {
  '&': '&amp;',
  '<': '&lt;',
  '>': '&gt;',
  '"': '&quot;',
  "'": '&#39;',
};

String escapa(String s) {
  final buffer = StringBuffer();
  // `runes` e não `codeUnits`: `runes` itera CARACTERES Unicode completos, e
  // `codeUnits` itera unidades UTF-16 -- que quebram um emoji ao meio. Os
  // dados deste projeto têm acentos, que cabem em uma unidade, mas depender
  // disso seria depender dos dados em vez do tipo.
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    buffer.write(_mapaEscape[c] ?? c);
  }
  return buffer.toString();
}

String milhar(int n) {
  final s = n.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(s[i]);
  }
  return buffer.toString();
}

String moeda(int centavos) {
  final negativo = centavos < 0;
  final valor = centavos.abs();
  // `~/` é a divisão INTEIRA do Dart. `/` devolve `double`, e o tipo de
  // retorno diferente faz o compilador recusar -- a linguagem obriga a
  // escolher, em vez de converter em silêncio.
  final texto =
      '${milhar(valor ~/ 100)},${(valor % 100).toString().padLeft(2, '0')}';
  return negativo ? '-$texto' : texto;
}

// ---------------------------------------------------------------------------

String renderiza(Orcamento dados) {
  final linhas = <String>[];

  linhas.add('<table class="orcamento">');
  linhas.add('  <caption>${escapa(dados.titulo)}</caption>');
  linhas.add('  <thead>');
  linhas.add('    <tr><th>item</th><th>categoria</th><th>valor</th></tr>');
  linhas.add('  </thead>');
  linhas.add('  <tbody>');

  // `LinkedHashMap` é o padrão do `Map` literal em Dart, e preserva a ordem
  // de inserção -- como o `Map` do JavaScript. Elm e PureScript precisaram
  // manter a ordem à mão, porque os dicionários deles são ordenados por
  // chave.
  final porCategoria = <Categoria, int>{};
  var total = 0;

  for (final l in dados.linhas) {
    final cat = l.categoria.name;
    linhas.add('    <tr class="${escapa(cat)}">'
        '<td>${escapa(l.item)}</td>'
        '<td>${escapa(cat)}</td>'
        '<td class="valor">${moeda(l.centavos)}</td>'
        '</tr>');

    porCategoria[l.categoria] = (porCategoria[l.categoria] ?? 0) + l.centavos;
    total += l.centavos;
  }

  linhas.add('  </tbody>');
  linhas.add('  <tfoot>');

  porCategoria.forEach((cat, soma) {
    linhas.add('    <tr class="subtotal"><td colspan="2">subtotal '
        '${escapa(cat.name)}</td><td class="valor">${moeda(soma)}</td></tr>');
  });

  linhas.add('    <tr class="total"><td colspan="2">total</td>'
      '<td class="valor">${moeda(total)}</td></tr>');
  linhas.add('  </tfoot>');
  linhas.add('</table>');

  return '${linhas.join('\n')}\n';
}

// ---------------------------------------------------------------------------
// A fronteira: decodificação explícita.
//
// `jsonDecode` devolve `dynamic`, que é o `any` do Dart -- e é o ponto em que
// a garantia de nulo para. A diferença para o `as Orcamento` do TypeScript:
// aqui cada campo é CHECADO, e a falha é um valor de retorno.
// ---------------------------------------------------------------------------

({Orcamento? dados, String? erro}) decodifica(String texto) {
  final Object? bruto;
  try {
    bruto = jsonDecode(texto);
  } on FormatException catch (e) {
    return (dados: null, erro: 'JSON invalido: ${e.message}');
  }

  if (bruto is! Map<String, dynamic>) {
    return (dados: null, erro: 'a raiz nao e um objeto');
  }

  final titulo = bruto['titulo'];
  if (titulo is! String) {
    return (dados: null, erro: 'titulo ausente ou nao e texto');
  }

  final brutas = bruto['linhas'];
  if (brutas is! List) {
    return (dados: null, erro: 'linhas ausente ou nao e lista');
  }

  final linhas = <Linha>[];
  for (var i = 0; i < brutas.length; i++) {
    final l = brutas[i];
    if (l is! Map<String, dynamic>) {
      return (dados: null, erro: 'linha $i nao e um objeto');
    }

    final item = l['item'];
    if (item is! String) {
      return (dados: null, erro: 'linha $i: item nao e texto');
    }

    final centavos = l['centavos'];
    if (centavos is! int) {
      return (dados: null, erro: 'linha $i: centavos nao e inteiro');
    }

    final catTexto = l['categoria'];
    if (catTexto is! String) {
      return (dados: null, erro: 'linha $i: categoria nao e texto');
    }

    final categoria = Categoria.deTexto(catTexto);
    if (categoria == null) {
      return (dados: null, erro: 'linha $i: categoria desconhecida: $catTexto');
    }

    linhas.add(Linha(item: item, categoria: categoria, centavos: centavos));
  }

  return (dados: Orcamento(titulo: titulo, linhas: linhas), erro: null);
}

void main(List<String> args) {
  final livres = args.where((a) => !a.startsWith('--')).toList();

  // De `dart/bin/` para a raiz do projeto.
  final raiz = Directory.current.path;
  final entrada = livres.isNotEmpty
      ? livres.first
      : '$raiz/dados/orcamento.json';

  final arquivo = File(entrada);
  if (!arquivo.existsSync()) {
    stderr.writeln('nao achei $entrada');
    exit(66);
  }

  final r = decodifica(arquivo.readAsStringSync());

  if (r.erro != null) {
    stderr.writeln(r.erro);
    exit(65);
  }

  final dados = r.dados!;
  if (dados.linhas.isEmpty) {
    stderr.writeln('o orcamento nao tem linhas');
    exit(65);
  }

  // `stdout.write`, e não `print`: o segundo acrescenta `\n`, e `renderiza`
  // já termina com uma. A saída teria duas, e o `cmp` acusaria um byte --
  // a mesma armadilha que o `log` do PureScript trouxe neste projeto.
  stdout.write(renderiza(dados));
}
