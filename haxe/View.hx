/*  View.hx -- a mesma view, em Haxe, compilada para DOIS alvos que este
    projeto ja tem como implementacoes separadas.

        haxe -cp haxe -main View -js      saida/haxe.js
        haxe -cp haxe -main View -php     haxe/php_out
        node saida/haxe.js dados/orcamento.json
        php  haxe/php_out/index.php dados/orcamento.json

    ## Por que esta linguagem, e por que ela fecha a conta

    O p04 tem `js/view.js` e `php/view.php` como implementacoes INDEPENDENTES,
    escritas uma de cada vez, comparadas contra a mesma referencia. Haxe
    compila para JavaScript E para PHP -- e tambem para Python, C++, Java, C#
    e Lua, que este portfolio tem em outros projetos.

    Entao este arquivo faz o que nenhum outro do diretorio faz: UMA fonte,
    DOIS alvos, os dois conferidos byte a byte contra a mesma referencia que
    as implementacoes escritas a mao.

    A pergunta que isso responde nao e "Haxe funciona?". E: **"escreva uma
    vez, rode em qualquer lugar" sobrevive a um `cmp`?**

    ## A resposta curta: sobrevive, e com uma ressalva MEDIDA

    Os dois alvos produzem o mesmo HTML para a referencia. Mas o `Int` do
    Haxe nao e o mesmo numero nos dois, e o limiar foi MEDIDO -- com uma
    correcao da minha primeira hipotese.

    Eu supus que o limite do alvo JS fosse 2^53, por o `Number` do JavaScript
    ser Float64. Errado. O `Std.int()` do alvo JS compila para `x | 0`, que e
    uma operacao de 32 BITS -- e ela DA A VOLTA.

    Medido, com um unico item no orcamento:

        centavos        alvo JS                 alvo PHP
        ------------    --------------------    --------------------
        214748364799     2.147.483.647,99        2.147.483.647,99
        214748364800    -2.147.483.648,00        2.147.483.648,00

    Um centavo de diferenca na entrada, e o alvo JS INVERTE O SINAL do total.
    O limiar exato e R$ 2.147.483.648,00 -- nao 2^53 centavos, e sim o ponto
    em que `valor / 100` passa de `Int32::MAX`.

    E isso e precisamente o comportamento que o `crystal/view.cr` deste mesmo
    diretorio chama de indefensavel. Entre as tres respostas ao estouro:

        promover    -- o Ruby, cujo Integer e ilimitado
        levantar    -- o Crystal, que da OverflowError
        dar a volta -- o C, e o alvo JavaScript do Haxe

    o alvo JS faz a terceira, e faz CALADO: compilacao com codigo 0, execucao
    com codigo 0, e um total NEGATIVO a partir de uma entrada positiva.

    O `haxe/divergencia.sh` publica a medicao. E a ressalva honesta sobre
    linguagens que compilam para outras: o tipo que elas chamam de `Int` e o
    tipo do ALVO, e nao um tipo da linguagem -- e a ferramenta nao avisa onde
    os alvos deixam de concordar.

    ## O ACHADO: o remendo por alvo, para imprimir uma linha

    O alvo JavaScript do Haxe NAO tem `Sys`:

        Sonda.hx:5: Accessing this field requires a system platform
                    (php,neko,cpp,etc.)

    E nao e falta de configuracao -- `-D nodejs` nao muda nada. O alvo JS
    presume NAVEGADOR, onde nao existe saida padrao, argumento de linha de
    comando nem sistema de arquivos. Entao `Sys.print`, `Sys.args` e
    `sys.io.File` simplesmente nao estao la.

    A consequencia esta embaixo: seis funcoes com `#if js`, uma para cada
    operacao de entrada e saida. Para IMPRIMIR UMA LINHA.

    A alternativa seria a biblioteca `hxnodejs` do haxelib, que resolve isso
    de forma idiomatica -- e que exigiria rede e um gerenciador de pacotes a
    mais no portfolio. O remendo a mao e mais honesto aqui: ele deixa a
    costura VISIVEL no codigo, que e o assunto.

    ## E o outro achado: o alvo PHP exige uma extensao, e nao avisa

    O PHP gerado estourou em execucao com

        Call to undefined function mb_internal_encoding()

    O codigo de inicializacao do alvo PHP usa `mbstring`, e o compilador Haxe
    nao diz isso em lugar nenhum: a compilacao sai com codigo 0 e o programa
    morre ao rodar. Resolvido com `php-mbstring`, que esta registrado no
    AMBIENTE.md do portfolio.

    Um compilador que gera codigo para uma plataforma sabe de quais extensoes
    ele depende. Nao avisar e escolha, nao limitacao.
*/

class View {

  // -------------------------------------------------------------------------
  // O REMENDO POR ALVO.
  //
  // Seis funcoes, uma para cada operacao de E/S, cada uma com `#if js`. Ver o
  // achado no cabecalho: o alvo JavaScript do Haxe nao tem `Sys` porque
  // presume navegador.
  //
  // `js.Syntax.code` e nao `untyped __js__`: o compilador avisa que o segundo
  // esta obsoleto (WDeprecated), e aviso ignorado e divida.
  // -------------------------------------------------------------------------

  static function emite(s: String): Void {
#if js
    js.Syntax.code('process.stdout.write({0})', s);
#else
    Sys.print(s);
#end
  }

  static function erro(s: String): Void {
#if js
    js.Syntax.code('process.stderr.write({0})', s);
#else
    Sys.stderr().writeString(s);
#end
  }

  static function argumentos(): Array<String> {
#if js
    return js.Syntax.code('process.argv.slice(2)');
#else
    return Sys.args();
#end
  }

  static function le(caminho: String): String {
#if js
    return js.Syntax.code('require("fs").readFileSync({0}, "utf8")', caminho);
#else
    return sys.io.File.getContent(caminho);
#end
  }

  static function existe(caminho: String): Bool {
#if js
    return js.Syntax.code('require("fs").existsSync({0})', caminho);
#else
    return sys.FileSystem.exists(caminho);
#end
  }

  static function sai(codigo: Int): Void {
#if js
    js.Syntax.code('process.exit({0})', codigo);
#else
    Sys.exit(codigo);
#end
  }

  // -------------------------------------------------------------------------
  // O escape, caractere por caractere.
  //
  // UMA passagem pela cadeia, montando a saida -- e nao cinco `replace`
  // encadeados. O motivo e o mesmo que o ruby/view.rb e o crystal/view.cr
  // documentam: trocar `<` antes de `&` daria `&amp;lt;`, porque o segundo
  // `replace` reprocessaria o `&` que o primeiro escreveu.
  //
  // O Haxe nao tem `gsub` com mapa como o Ruby e o Crystal, entao o laco e
  // explicito. E com `StringBuf` e nao `+=`: no alvo JS a concatenacao
  // repetida de String e otimizada pelo motor, no alvo PHP nao
  // necessariamente -- e um arquivo que roda em dois alvos nao pode apostar
  // na otimizacao de um deles.
  // -------------------------------------------------------------------------

  static function escapa(texto: String): String {
    var fora = new StringBuf();
    for (i in 0...texto.length) {
      var c = texto.charAt(i);
      switch (c) {
        case "&": fora.add("&amp;");
        case "<": fora.add("&lt;");
        case ">": fora.add("&gt;");
        case "\"": fora.add("&quot;");
        case "'": fora.add("&#39;");
        default: fora.add(c);
      }
    }
    return fora.toString();
  }

  // -------------------------------------------------------------------------
  // Dinheiro, de centavos inteiros.
  //
  // Nenhum ponto flutuante na FORMATACAO: `Std.int(c / 100)` e `c % 100`
  // mantem a conta em inteiro. Ver a ressalva do cabecalho sobre o que `Int`
  // significa em cada alvo -- que e outra coisa, e esta medida separadamente.
  // -------------------------------------------------------------------------

  static function milhar(numero: Int): String {
    var s = Std.string(numero);
    var fora = new StringBuf();
    for (i in 0...s.length) {
      if (i > 0 && (s.length - i) % 3 == 0) fora.add(".");
      fora.add(s.charAt(i));
    }
    return fora.toString();
  }

  static function moeda(centavos: Int): String {
    var negativo = centavos < 0;
    var abs = negativo ? -centavos : centavos;
    var inteiro = Std.int(abs / 100);
    var resto = abs % 100;
    var texto = milhar(inteiro) + "," + StringTools.lpad(Std.string(resto), "0", 2);
    return negativo ? "-" + texto : texto;
  }

  // -------------------------------------------------------------------------

  static function renderiza(dados: Dynamic): String {
    var linhas = new Array<String>();

    linhas.push('<table class="orcamento">');
    linhas.push("  <caption>" + escapa(dados.titulo) + "</caption>");
    linhas.push("  <thead>");
    linhas.push("    <tr><th>item</th><th>categoria</th><th>valor</th></tr>");
    linhas.push("  </thead>");
    linhas.push("  <tbody>");

    // `Map` do Haxe preserva a ordem de insercao nos dois alvos -- conferido,
    // nao suposto, porque e justamente o tipo de garantia que um compilador
    // para multiplos alvos pode cumprir num e nao no outro. E o que mantem o
    // rodape na ordem de primeira aparicao em vez de alfabetica.
    var porCategoria = new Map<String, Int>();
    var ordem = new Array<String>();
    var total = 0;

    var itens: Array<Dynamic> = dados.linhas;
    for (l in itens) {
      var categoria: String = l.categoria;
      var item: String = l.item;
      var centavos: Int = l.centavos;

      linhas.push('    <tr class="' + escapa(categoria) + '">'
        + "<td>" + escapa(item) + "</td>"
        + "<td>" + escapa(categoria) + "</td>"
        + '<td class="valor">' + moeda(centavos) + "</td>"
        + "</tr>");

      if (!porCategoria.exists(categoria)) {
        porCategoria.set(categoria, 0);
        // A ordem e guardada A MAO, num Array, em vez de confiada ao Map.
        //
        // O Map do Haxe preserva a ordem nos dois alvos HOJE, e isso esta
        // conferido. Mas a documentacao da linguagem nao PROMETE isso, e uma
        // garantia que depende do alvo e exatamente o que um arquivo
        // multi-alvo nao deve assumir -- o rodape em ordem alfabetica em vez
        // de ordem de aparicao seria uma divergencia silenciosa num alvo so.
        ordem.push(categoria);
      }
      porCategoria.set(categoria, porCategoria.get(categoria) + centavos);
      total += centavos;
    }

    linhas.push("  </tbody>");
    linhas.push("  <tfoot>");

    for (cat in ordem) {
      linhas.push('    <tr class="subtotal"><td colspan="2">subtotal '
        + escapa(cat) + '</td><td class="valor">'
        + moeda(porCategoria.get(cat)) + "</td></tr>");
    }

    linhas.push('    <tr class="total"><td colspan="2">total</td>'
      + '<td class="valor">' + moeda(total) + "</td></tr>");
    linhas.push("  </tfoot>");
    linhas.push("</table>");

    return linhas.join("\n") + "\n";
  }

  // -------------------------------------------------------------------------
  // O modo que mostra o que o alvo faz com o inteiro.
  //
  // Os outros arquivos deste diretorio tem `--mostra-divergencia` para a
  // biblioteca de escape. Aqui a divergencia que importa e OUTRA, e e entre
  // os dois alvos do mesmo arquivo.
  // -------------------------------------------------------------------------

  static function mostraAlvo(): Int {
    var alvo = #if js "js" #elseif php "php" #else "?" #end;
    erro("alvo: " + alvo + "\n");

    // As duas medicoes, nesta ordem: a que eu supus e a que vale.
    //
    // 2^53 e o limite de PRECISAO do Number do JavaScript, e e real -- mas
    // nao e onde o dinheiro quebra. O que quebra primeiro e o `Std.int`,
    // que no alvo JS compila para `x | 0`: 32 bits, com volta.
    var p53 = 9007199254740993;  // 2^53 + 1
    erro("2^53 + 1 = " + Std.string(p53) + "\n");
    erro("  perdeu o 1? " + Std.string(p53 == 9007199254740992) + "\n");

    // O limiar que importa: Int32::MAX * 100 centavos.
    //
    // E UM TERCEIRO ACHADO, que apareceu ao escrever estas duas linhas: o
    // compilador RECUSA o literal.
    //
    //     erro(moeda(214748364800));
    //     View.hx:299: Float should be Int
    //     ... For function argument 'centavos'
    //
    // Ele sabe que 214748364800 nao cabe em Int, e diz. Mas o MESMO valor
    // chegando por haxe.Json.parse como Dynamic e atribuido a Int passa sem
    // nenhuma conferencia -- que e exatamente o caminho que o main() usa.
    //
    // O compilador pega o LITERAL e nao pega o DADO. E o dado e que vem de
    // fora.
    //
    // Por isso a medicao abaixo passa pelo JSON: para exercitar o caminho
    // real, e nao o que o compilador consegue ver.
    var abaixo: Dynamic = haxe.Json.parse('{"c": 214748364799}');
    var acima: Dynamic = haxe.Json.parse('{"c": 214748364800}');
    var ca: Int = abaixo.c;
    var cb: Int = acima.c;
    erro("moeda(214748364799) = " + moeda(ca) + "\n");
    erro("moeda(214748364800) = " + moeda(cb) + "\n");
    return 0;
  }

  // -------------------------------------------------------------------------

  static function main() {
    var args = argumentos();

    for (a in args) {
      if (a == "--mostra-alvo") {
        sai(mostraAlvo());
        return;
      }
    }

    var livres = new Array<String>();
    for (a in args) if (a.substr(0, 2) != "--") livres.push(a);

    var entrada = livres.length > 0 ? livres[0] : "dados/orcamento.json";

    if (!existe(entrada)) {
      erro("nao achei " + entrada + "\n");
      sai(66);
      return;
    }

    var dados: Dynamic = haxe.Json.parse(le(entrada));

    var itens: Array<Dynamic> = dados.linhas;
    if (itens == null || itens.length == 0) {
      erro("o orcamento nao tem linhas\n");
      sai(65);
      return;
    }

    emite(renderiza(dados));
  }
}
