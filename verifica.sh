#!/usr/bin/env bash
# verifica.sh — a suíte do p04-webstack.
#
# A tese é que **o navegador não liga para a linguagem**, e por isso a
# comparação só é honesta se as saídas forem idênticas. O instrumento é `cmp`
# sobre o HTML gerado, e qualquer diferença é ou defeito, ou uma decisão que
# o `CONTRATO.md` não fixou.
#
# Nunca `set -e`: ele aborta no primeiro `[ ]` falso e a suíte vira "para no
# primeiro erro" em vez de "relata todos".
set -uo pipefail

cd "$(dirname "$0")"

OK=0
FALHOU=0
PULADO=0

EXIGE="${P04_EXIGE:-0}"

verde()    { printf '\033[32m%s\033[0m' "$1"; }
vermelho() { printf '\033[31m%s\033[0m' "$1"; }
cinza()    { printf '\033[90m%s\033[0m' "$1"; }

passa() { printf '  %s    %s\n' "$(verde ok)" "$1"; OK=$((OK+1)); }
falha() { printf '  %s %s\n' "$(vermelho FALHA)" "$1"; FALHOU=$((FALHOU+1)); }
pula()  {
    if [ "$EXIGE" = "1" ]; then
        printf '  %s %s\n' "$(vermelho FALHA)" "$1 (P04_EXIGE=1)"
        FALHOU=$((FALHOU+1))
    else
        printf '  %s  %s\n' "$(cinza pulado)" "$1"
        PULADO=$((PULADO+1))
    fi
}
secao() { printf '\n%s\n' "$(cinza "$1")"; }
tem()   { command -v "$1" >/dev/null 2>&1; }

# O cache de node_modules fica FORA de /mnt/c.
#
# Medido no p14-first-code: com os arquivos do node_modules no sistema de
# arquivos do Windows visto pelo WSL2, uma execucao custou 1m38s contra 1,7s
# no ext4 -- 60x, e noventa segundos de espera de I/O para tres de CPU.
CACHE="${P04_CACHE:-$HOME/.cache/p04-webstack}"

mkdir -p saida

ESPERADO=dados/esperado/view.html

printf '\n%s\n' '=============================================================='
printf '%s\n' 'webstack — a mesma view, byte a byte, em N linguagens'
printf '%s\n' '=============================================================='

# Compara a saída de um renderizador com o HTML de referência.
#
# O comando roda SEM cano: capturar em arquivo e só então comparar. Um `| head`
# fecha o cano antes do fim, o produtor recebe EPIPE, e o sintoma é
# indistinguível de travamento -- aconteceu quatro vezes neste portfólio.
compara() {  # $1 = rótulo, $2 = arquivo de saída, $3.. = comando
    local rotulo="$1" arq="$2"; shift 2
    if ! "$@" > "$arq" 2>"${arq%.html}.err"; then
        falha "$rotulo: o comando saiu com erro"
        head -3 "${arq%.html}.err" | sed 's/^/        /'
        return
    fi
    if cmp -s "$ESPERADO" "$arq"; then
        passa "$rotulo: idêntico à referência, byte a byte"
    else
        falha "$rotulo divergiu"
        diff "$ESPERADO" "$arq" | head -4 | sed 's/^/        /'
    fi
}

# ---------------------------------------------------------------------------
secao 'js/ — a referência, sem camada intermediária'

if ! tem node; then
    falha 'node ausente: sem a referência não há o que comparar'
    printf '\n  %s passaram, %s falharam\n\n' "$(verde "$OK")" "$FALHOU"
    exit 1
fi

if node js/view.js --gravar >/dev/null 2>&1 && [ -s "$ESPERADO" ]; then
    passa 'a referência em JavaScript é regerada'
else
    falha 'a referência não foi gerada'
fi

# Todo registro do contrato, conferido no HTML de referência.
#
# Cada um destes e um item do CONTRATO.md, e nao a media: sao os lugares onde
# implementacoes divergem, e onde um teste de "renderizou algo" nao olha.
if [ -s "$ESPERADO" ]; then
    # Os CINCO caracteres de escape, todos presentes.
    faltando=''
    for e in '&amp;' '&lt;' '&gt;' '&quot;' '&#39;'; do
        grep -q -- "$e" "$ESPERADO" || faltando="$faltando $e"
    done
    if [ -z "$faltando" ]; then
        passa 'os cinco escapes aparecem na saída (os dados forçam todos)'
    else
        falha "escapes ausentes:$faltando"
    fi

    # `&#039;` com zero a esquerda e a forma do PHP, e o contrato escolheu a
    # outra. Se ela aparecer, alguma implementacao trocou a funcao a mao pela
    # da biblioteca.
    if ! grep -q '&#039;' "$ESPERADO"; then
        passa 'nenhum &#039; (a forma do PHP) na saída'
    else
        falha 'apareceu &#039;: alguma implementação usou htmlspecialchars'
    fi

    # Separador de milhar, e virgula decimal.
    if grep -q '7\.072,30' "$ESPERADO"; then
        passa 'o total sai como 7.072,30 (milhar com ponto, decimal com vírgula)'
    else
        falha 'a formatação de dinheiro mudou'
        grep -o 'class="valor">[^<]*' "$ESPERADO" | tail -1 | sed 's/^/        /'
    fi

    # Nenhum espaco no fim de linha, e quebra final.
    if ! grep -qE ' $' "$ESPERADO"; then
        passa 'nenhum espaço em branco no fim de linha'
    else
        falha 'há espaço no fim de alguma linha'
    fi

    if [ -n "$(tail -c 1 "$ESPERADO")" ]; then
        falha 'o arquivo não termina com quebra de linha'
    else
        passa 'o arquivo termina com quebra de linha'
    fi

    # Nenhum CRLF. O contrato fixa `\n`, e o padrao em Windows e o outro.
    if ! grep -qU $'\r' "$ESPERADO" 2>/dev/null; then
        passa 'terminador é LF, nunca CRLF'
    else
        falha 'há CRLF no arquivo de referência'
    fi
fi

# Orcamento vazio tem de FALHAR, e nao renderizar tabela vazia.
echo '{"titulo":"vazio","linhas":[]}' > saida/vazio.json
if node js/view.js saida/vazio.json >/dev/null 2>&1; then
    falha 'orçamento vazio foi aceito: a view renderizou tabela sem linhas'
else
    passa 'orçamento vazio faz a view falhar, em vez de renderizar nada'
fi
rm -f saida/vazio.json

# ---------------------------------------------------------------------------
secao 'os outros renderizadores, contra a referência'

if tem php; then
    compara 'PHP' saida/php.html php php/view.php
else
    pula 'php ausente: sudo apt-get install php-cli'
fi

if tem ruby; then
    compara 'Ruby' saida/ruby.html ruby ruby/view.rb
else
    pula 'ruby ausente: sudo apt-get install ruby'
fi

if ! tem tsc; then
    pula 'tsc ausente: npm install -g typescript'
else
    # Os tipos do node vêm do cache, fora de /mnt/c. Instalado sob demanda.
    #
    # ## Duas correções que o CI ensinou, e a segunda é a que importa
    #
    # **1. `/usr/bin/npm` não existe em todo lugar.** A primeira versão o
    # chamava por caminho absoluto, porque nesta máquina `command -v npm`
    # resolve para o npm do WINDOWS vazando no PATH do WSL. No runner do
    # GitHub o `setup-node` instala em outro diretório, e o caminho absoluto
    # não existe.
    #
    # A escolha agora é explícita: usa `/usr/bin/npm` **se existir**, e cai
    # para o do PATH. Local pega o do Linux; no CI pega o do setup-node.
    #
    # **2. A falha da instalação estava ESCONDIDA.** A primeira versão
    # redirecionava tudo para `/dev/null`, e quando o `npm install` falhou no
    # CI o sintoma que apareceu foi
    #
    #     FALHA o TypeScript não compila
    #     error TS2688: Cannot find type definition file for 'node'
    #
    # que manda procurar no TypeScript um defeito que estava na instalação.
    # É o modo de falha mais recorrente deste portfólio -- o instrumento
    # dizendo "ok" sem ter verificado, ou acusando a peça errada.
    NPM=/usr/bin/npm
    [ -x "$NPM" ] || NPM="$(command -v npm || true)"

    if [ -z "$NPM" ]; then
        falha 'npm ausente: não consigo instalar @types/node'
    elif [ ! -d "$CACHE/node_modules/@types/node" ]; then
        mkdir -p "$CACHE"
        cp ts/package.json "$CACHE/"
        saida_npm=$(cd "$CACHE" && "$NPM" install --no-audit --no-fund 2>&1)
        if [ ! -d "$CACHE/node_modules/@types/node" ]; then
            falha 'o npm install não trouxe @types/node'
            printf '%s\n' "$saida_npm" | tail -4 | sed 's/^/        /'
        fi
    fi

    if tsc -p ts --typeRoots "$CACHE/node_modules/@types" >/dev/null 2>&1 \
       && [ -f ts/build/view.js ]; then
        passa 'o TypeScript compila com strict e sete checagens extras'
        compara 'TypeScript' saida/ts.html node ts/build/view.js
    else
        falha 'o TypeScript não compila'
        tsc -p ts --typeRoots "$CACHE/node_modules/@types" 2>&1 | head -3 \
            | sed 's/^/        /'
    fi

    # O TESTE NEGATIVO: o tsc TEM de recusar `tipos_pegam.ts.erro`.
    #
    # E a suite confere os CODIGOS, e nao apenas "falhou": um arquivo de teste
    # negativo que falhasse pelo motivo errado -- um `import` quebrado, por
    # exemplo -- passaria despercebido e nao provaria nada sobre tipos.
    cp ts/tipos_pegam.ts.erro ts/.negativo.ts
    codigos=$(tsc --noEmit --strict --target ES2022 --moduleResolution node \
                  --module commonjs \
                  --typeRoots "$CACHE/node_modules/@types" ts/.negativo.ts 2>&1 \
              | grep -oE 'error TS[0-9]+' | sort -u | tr '\n' ' ')
    rm -f ts/.negativo.ts

    faltam=''
    for c in TS2322 TS2561 TS2345 TS18048; do
        printf '%s' "$codigos" | grep -q "$c" || faltam="$faltam $c"
    done

    if [ -z "$faltam" ]; then
        passa "o tsc recusa os quatro bugs, com os códigos esperados"
        printf '        %s\n' "$codigos"
    else
        falha "o tsc não pegou:$faltam"
        printf '        achou: %s\n' "$codigos"
    fi
fi

if tem coffee; then
    if coffee -c -o coffee/build coffee/view.coffee >/dev/null 2>&1 \
       && [ -f coffee/build/view.js ]; then
        passa 'o CoffeeScript compila (uma linguagem de 2010, em 2026)'
        compara 'CoffeeScript' saida/coffee.html node coffee/build/view.js
    else
        falha 'o CoffeeScript não compila'
    fi
else
    pula 'coffee ausente: npm install -g coffeescript'
fi

# ---------------------------------------------------------------------------
secao 'as três vias tipadas: Elm, PureScript e Dart'

if ! tem elm; then
    pula 'elm ausente: npm install -g elm@0.19.1-6'
else
    if (cd elm && elm make src/View.elm --optimize --output=build/elm.js) \
            >/dev/null 2>&1 && [ -f elm/build/elm.js ]; then
        passa 'o Elm compila com --optimize'
    else
        falha 'o Elm não compila'
        (cd elm && elm make src/View.elm --output=build/elm.js 2>&1) \
            | head -6 | sed 's/^/        /'
    fi

    if [ -f elm/build/elm.js ]; then
        compara 'Elm' saida/elm.html node elm/roda.js
    fi

    # O Elm fala com o mundo SO por port, e o programa declara duas. Se uma
    # sumir, o `roda.js` perde a mensagem e a saida fica vazia -- o modo de
    # falha que este portfolio persegue. O teste trava as duas.
    if grep -q '^port emite' elm/src/View.elm \
       && grep -q '^port falha' elm/src/View.elm; then
        passa 'o Elm declara as duas ports: saída e erro, separadas'
    else
        falha 'alguma port do Elm sumiu'
    fi
fi

if ! tem spago; then
    pula 'spago ausente: npm install -g purescript@0.15.15 spago@0.21.0'
else
    if (cd purescript && spago build) >/dev/null 2>&1; then
        passa 'o PureScript compila'
        # `spago run` roda a partir de purescript/, e o caminho dos dados e
        # relativo a ele -- resolvido pelo caminhoPadrao do FFI.
        saida_ps=saida/purs.html
        if (cd purescript && spago run) > "$saida_ps" 2>"${saida_ps%.html}.err"; then
            if cmp -s "$ESPERADO" "$saida_ps"; then
                passa 'PureScript: idêntico à referência, byte a byte'
            else
                falha 'PureScript divergiu'
                diff "$ESPERADO" "$saida_ps" | head -4 | sed 's/^/        /'
            fi
        else
            falha 'o PureScript falhou ao rodar'
            tail -4 "${saida_ps%.html}.err" | sed 's/^/        /'
        fi
    else
        falha 'o PureScript não compila'
    fi

    # Os construtores TEM de ser passados para o FFI, e nao fabricados em JS.
    #
    # A primeira versao criava `{ tag: 'Fixo' }` no JavaScript. Compilou, e
    # quebrou em EXECUCAO com `Failed pattern match` -- porque o PureScript
    # representa construtor nulario como singleton proprio. O compilador nao
    # tinha como saber: a assinatura do `foreign import` e uma promessa.
    # A verificacao distingue CODIGO de COMENTARIO, e a primeira versao nao
    # distinguia: ela usava `grep -q "tag: 'Fixo'"` e FALHOU, porque o proprio
    # comentario do Main.js cita essa construcao para explicar por que ela
    # quebra.
    #
    # Foi a QUINTA vez que esse padrao apareceu nesta sessao: `Option
    # VBASupport` (p12), `methodsFor:` e o separador de chunk (p14),
    # `Taxa / 10000.0` (p13), e agora este. A correcao e sempre a mesma -- uma
    # passagem que rastreia o estado de comentario da linguagem -- e vale
    # repetir o porque: GREP NAO SABE ONDE O CODIGO TERMINA.
    if python3 - <<'PY'
import io
import re
import sys

texto = io.open('purescript/src/Main.js', encoding='utf-8').read()

# Remove comentarios de bloco e de linha. O regex e suficiente aqui porque o
# arquivo nao tem `//` dentro de string nem de regex -- e se tivesse, o teste
# acusaria e a correcao seria um analisador de verdade.
codigo = re.sub(r'/\*.*?\*/', '', texto, flags=re.S)
codigo = re.sub(r'//[^\n]*', '', codigo)

problemas = []
if re.search(r"tag:\s*'Fixo'", codigo):
    problemas.append('o FFI voltou a fabricar construtor em JS')
if 'Fixo) => (Variavel)' not in codigo:
    problemas.append('o FFI nao recebe mais os construtores')

for p in problemas:
    print('        ' + p, file=sys.stderr)
sys.exit(1 if problemas else 0)
PY
    then
        passa 'o FFI recebe os construtores, em vez de imitá-los em JS'
    else
        falha 'o FFI voltou a fabricar construtor: quebra em execução'
    fi
fi

DART="${DART_BIN:-$HOME/dart/dart-sdk/bin/dart}"
if [ ! -x "$DART" ]; then
    DART="$(command -v dart || true)"
fi

if [ -z "$DART" ] || [ ! -x "$DART" ]; then
    pula 'dart ausente: ver o README para instalar o SDK (livre, BSD)'
else
    if "$DART" analyze dart 2>&1 | grep -q 'No issues found'; then
        passa 'o Dart passa na análise estática sem um único aviso'
    else
        falha 'o Dart tem avisos de análise'
        "$DART" analyze dart 2>&1 | head -5 | sed 's/^/        /'
    fi

    compara 'Dart' saida/dart.html "$DART" run dart/bin/view.dart
fi

# ---------------------------------------------------------------------------
secao 'crystal/ — o experimento CONTROLADO: a sintaxe do Ruby, com tipos'

# As outras comparacoes deste projeto trocam sintaxe, biblioteca, runtime e
# tipos de uma vez -- se o PHP divergir do JavaScript, a causa pode ser
# qualquer uma das quatro.
#
# Crystal tem a sintaxe do Ruby quase caractere por caractere, e um sistema de
# tipos estatico compilado. Entao `crystal/view.cr` ao lado de `ruby/view.rb`
# ISOLA o sistema de tipos como unica variavel.
if ! tem crystal; then
    pula 'crystal ausente: sudo apt-get install --no-install-recommends crystal'
else
    if crystal build --release -o crystal/bin_view crystal/view.cr            > saida/crystal_build.err 2>&1 && [ -x crystal/bin_view ]; then
        passa 'o Crystal compila'
    else
        falha 'o Crystal não compila'
        grep -oE 'Error:.*' saida/crystal_build.err | head -3 | sed 's/^/        /'
    fi

    if [ -x crystal/bin_view ]; then
        compara 'Crystal' saida/crystal.html ./crystal/bin_view dados/orcamento.json

        # Os mesmos codigos de saida do ruby/view.rb: 66 para arquivo ausente,
        # 65 para orcamento sem linhas. Nao e cosmetico -- um renderizador que
        # devolve zero com entrada ruim mente para quem o chama.
        ./crystal/bin_view /nao/existe.json > /dev/null 2>&1
        r1=$?
        echo '{"titulo":"vazio","linhas":[]}' > saida/vazio_cr.json
        ./crystal/bin_view saida/vazio_cr.json > /dev/null 2>&1
        r2=$?
        rm -f saida/vazio_cr.json
        if [ $r1 -eq 66 ] && [ $r2 -eq 65 ]; then
            passa 'os códigos de saída batem com o Ruby: 66 e 65'
        else
            falha "os códigos de saída divergem do Ruby: $r1 e $r2, esperava 66 e 65"
        fi

        # O EXPERIMENTO: o Integer do Ruby e ilimitado, o Int32 do Crystal nao.
        #
        #     ruby    -e 'a = 2_000_000_000; puts a + a'  ->  4000000000
        #     crystal -e 'a = 2_000_000_000; puts a + a'  ->  OverflowError
        #
        # Em centavos, Int32::MAX e R$ 21.474.836,47. O view.cr escolheu Int64
        # e as_i64 -- e o script abaixo gera um MUTANTE que desfaz a escolha,
        # para que ela nao seja apenas uma afirmacao no comentario.
        saida_lim=$(timeout 1800 bash crystal/limite_inteiro.sh 2>&1); ret_lim=$?
        if [ $ret_lim -eq 0 ]; then
            printf '%s
' "$saida_lim"                 | grep -E 'Int32::MAX|renderiza|IDENTICOS|mutante com Int32'                 | sed 's/^  */        /'
            passa 'acima de R$ 21.474.836,47 Ruby e Crystal concordam, e o mutante Int32 falha'
        else
            falha 'o experimento controlado do limite de inteiro falhou'
            printf '%s
' "$saida_lim" | grep FALHA | head -3 | sed 's/^/        /'
        fi

        # O escape, pela terceira biblioteca. O php/view.php escreve `&#039;`,
        # o CGI.escapeHTML do Ruby escreve `&#39;`, e o HTML.escape do Crystal
        # tambem -- mas as tres implementacoes escrevem a funcao A MAO, porque
        # o contrato escolheu antes de medir qualquer biblioteca.
        if ./crystal/bin_view --mostra-divergencia > /dev/null 2>&1; then
            passa 'o modo que compara com HTML.escape roda e não contradiz o contrato'
        else
            falha 'o modo de divergência do Crystal falhou'
        fi
    fi
fi

# ---------------------------------------------------------------------------
secao 'haxe/ — UMA fonte, DOIS alvos que este projeto já tem à mão'

# O p04 tem js/view.js e php/view.php como implementacoes INDEPENDENTES,
# escritas uma de cada vez. O Haxe compila para os dois -- e tambem para
# Python, C++, Java, C# e Lua, que este portfolio tem em outros projetos.
#
# Entao a pergunta nao e "o Haxe funciona?", e sim: "escreva uma vez, rode em
# qualquer lugar" SOBREVIVE A UM `cmp`?
if ! tem haxe; then
    pula 'haxe ausente: sudo apt-get install --no-install-recommends haxe php-mbstring'
elif ! php -m 2>/dev/null | grep -qx mbstring; then
    # ACHADO: o alvo PHP do Haxe usa mb_internal_encoding no codigo de
    # inicializacao, e o compilador NAO diz isso -- sai com codigo 0 e o
    # programa morre ao rodar. Pulado com a causa nomeada em vez de falhar
    # com "Call to undefined function".
    pula 'php-mbstring ausente: o alvo PHP do Haxe morre sem ele'
else
    # Compilar os dois alvos, e conferir o CODIGO dos dois.
    #
    # Uma compilacao que falha deixa a saida ANTERIOR no lugar, e os testes
    # seguintes mediriam o arquivo velho. Quase aconteceu aqui: um
    # `Float should be Int` passou despercebido porque o `node saida/haxe.js`
    # continuou respondendo certo, com o JavaScript gerado antes do erro.
    rm -f saida/haxe.js; rm -rf haxe/php_out
    ok_js=0; ok_php=0
    haxe -cp haxe -main View -js saida/haxe.js > saida/haxe_js.err 2>&1         && [ -f saida/haxe.js ] && ok_js=1
    haxe -cp haxe -main View -php haxe/php_out > saida/haxe_php.err 2>&1         && [ -f haxe/php_out/index.php ] && ok_php=1

    if [ $ok_js -eq 1 ] && [ $ok_php -eq 1 ]; then
        passa 'a mesma fonte compila para JavaScript E para PHP'
    else
        falha "o Haxe não compilou os dois alvos (js=$ok_js php=$ok_php)"
        head -4 saida/haxe_js.err saida/haxe_php.err | sed 's/^/        /'
    fi

    if [ $ok_js -eq 1 ]; then
        compara 'Haxe → JavaScript' saida/haxe_js.html             node saida/haxe.js dados/orcamento.json
    fi
    if [ $ok_php -eq 1 ]; then
        compara 'Haxe → PHP' saida/haxe_php.html             php haxe/php_out/index.php dados/orcamento.json
    fi

    # O QUE NENHUM OUTRO ARQUIVO DESTE DIRETORIO PODE TESTAR: dois alvos da
    # MESMA fonte, contra a mesma referencia, e entre si.
    if [ $ok_js -eq 1 ] && [ $ok_php -eq 1 ]; then
        if cmp -s saida/haxe_js.html saida/haxe_php.html; then
            passa 'e os dois alvos concordam entre si, byte a byte'
        else
            falha 'os dois alvos da mesma fonte divergem'
            diff saida/haxe_js.html saida/haxe_php.html | head -4 | sed 's/^/        /'
        fi

        # E ONDE ELES DEIXAM DE CONCORDAR. O Int do Haxe e o inteiro do ALVO:
        # no JS o Std.int compila para `x | 0`, 32 bits, COM VOLTA. Um centavo
        # acima de R$ 2.147.483.647,99 o alvo JS INVERTE O SINAL do total.
        saida_div=$(timeout 1800 bash haxe/divergencia.sh 2>&1); ret_div=$?
        if [ $ret_div -eq 0 ]; then
            printf '%s
' "$saida_div" | grep -E '^  2147483|limiar e exatamente|inverte o SINAL'                 | sed 's/^  */        /'
            passa 'o limiar entre os alvos é R$ 2.147.483.648,00, e o JS inverte o sinal'
        else
            falha 'a medição entre os dois alvos falhou'
            printf '%s
' "$saida_div" | grep FALHA | head -3 | sed 's/^/        /'
        fi
    fi
fi

# ---------------------------------------------------------------------------
secao 'a divergência das bibliotecas de escape, medida'

# Estas duas verificacoes executam a comparacao em vez de confiar no
# CONTRATO.md. Uma afirmacao sobre comportamento de biblioteca que nao executa
# envelhece em silencio -- e as duas bibliotecas podem mudar.
if tem php; then
    if php php/view.php --mostra-divergencia 2>&1 | grep -q '&#039;'; then
        passa 'htmlspecialchars do PHP ainda escreve &#039; (daí o escape à mão)'
    else
        falha 'o PHP mudou o htmlspecialchars: revise o CONTRATO.md'
    fi
fi

if tem ruby; then
    if ruby ruby/view.rb --mostra-divergencia 2>&1 | grep -q 'CONCORDAM'; then
        passa 'CGI.escapeHTML do Ruby concorda com o contrato — por acidente'
    else
        falha 'o Ruby mudou o CGI.escapeHTML: revise o CONTRATO.md'
    fi
fi

# ---------------------------------------------------------------------------
secao 'sass/ e css/ — o artefato gerado está em dia?'

if ! tem sass; then
    pula 'sass ausente: npm install -g sass'
else
    antes=$(md5sum css/orcamento.css 2>/dev/null | cut -d' ' -f1)
    if sass --style=expanded --no-source-map sass/orcamento.scss \
            css/orcamento.css >/dev/null 2>&1; then
        passa 'o SCSS compila'
    else
        falha 'o SCSS não compila'
    fi
    depois=$(md5sum css/orcamento.css 2>/dev/null | cut -d' ' -f1)

    # O CSS e COMMITADO, porque e o que o navegador carrega. Se o SCSS mudar e
    # o CSS nao for regerado, o repositorio mostra uma coisa e serve outra.
    if [ -n "$antes" ] && [ "$antes" = "$depois" ]; then
        passa 'css/orcamento.css confere com o SCSS (recompilar não muda nada)'
    elif [ -z "$antes" ]; then
        falha 'css/orcamento.css não existia: ele é artefato commitado'
    else
        falha 'css/orcamento.css estava velho: o SCSS mudou e ele não'
    fi

    # O `@each` e a construcao sem equivalente em CSS puro, e e o unico motivo
    # de o Sass se pagar nesta folha de 40 linhas. Se ele sumir, o Sass perde
    # a justificativa -- e o CONTRATO.md afirma isso.
    if grep -q 'tr.fixo' css/orcamento.css \
       && grep -q 'tr.variavel' css/orcamento.css \
       && grep -q '@each' sass/orcamento.scss; then
        passa 'o @each gera as duas regras de categoria'
    else
        falha 'o @each do SCSS não está gerando as regras de categoria'
    fi
fi

# ---------------------------------------------------------------------------
secao 'graphql/ — o contrato dos dados'

GQL_PY=''
for cand in .venv/bin/python ../p10-query-lab/.venv/bin/python; do
    [ -x "$cand" ] && GQL_PY="$cand" && break
done

if [ -z "$GQL_PY" ]; then
    pula 'graphql-core ausente: python3 -m venv .venv && .venv/bin/pip install graphql-core'
else
    if "$GQL_PY" - <<'PY' 2>/dev/null
import io
import sys
from graphql import build_schema

s = build_schema(io.open('graphql/esquema.graphql', encoding='utf-8').read())

problemas = []
if 'Centavos' not in s.type_map:
    problemas.append('falta o escalar Centavos')
cat = s.type_map.get('Categoria')
if cat is None or sorted(cat.values) != ['fixo', 'variavel']:
    problemas.append('o enum Categoria mudou')
if 'orcamento' not in s.query_type.fields:
    problemas.append('Query.orcamento desapareceu')

for p in problemas:
    print('        ' + p, file=sys.stderr)
sys.exit(1 if problemas else 0)
PY
    then
        passa 'o esquema GraphQL é válido, com o escalar Centavos e o enum'
    else
        falha 'o esquema GraphQL mudou de forma incompatível'
    fi
fi

printf '\n%s\n' '=============================================================='
if [ "$PULADO" -gt 0 ]; then
    printf '  %s passaram, %s falharam, %s pulado(s)\n' \
        "$(verde "$OK")" "$FALHOU" "$(cinza "$PULADO")"
else
    printf '  %s passaram, %s falharam\n' "$(verde "$OK")" "$FALHOU"
fi
printf '%s\n\n' '=============================================================='

[ "$FALHOU" -eq 0 ]
