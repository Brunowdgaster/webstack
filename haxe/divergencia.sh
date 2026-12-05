#!/usr/bin/env bash
# divergencia.sh -- uma fonte, dois alvos, e onde eles deixam de concordar.
#
#     bash haxe/divergencia.sh
#
# ## O que isto mede
#
# O p04 tem `js/view.js` e `php/view.php` como implementacoes INDEPENDENTES.
# O `haxe/View.hx` compila para os dois. Entao a pergunta aqui nao e "o Haxe
# funciona?", e sim:
#
#     "escreva uma vez, rode em qualquer lugar" sobrevive a um `cmp`?
#
# Para a referencia do projeto, sim: os dois alvos dao HTML identico a ela e
# entre si.
#
# Fora da referencia, nao -- e o ponto exato esta medido abaixo.
#
# ## A hipotese que eu errei
#
# Supus que o limite do alvo JS fosse 2^53, por o `Number` do JavaScript ser
# Float64. O `Std.int()` do alvo JS compila para `x | 0`, que e uma operacao
# de 32 BITS -- e ela DA A VOLTA, trinta e duas potencias antes.
#
# Entre as tres respostas possiveis ao estouro -- promover (Ruby), levantar
# (Crystal), dar a volta (C) -- o `crystal/view.cr` deste mesmo diretorio
# chama a terceira de indefensavel. O alvo JavaScript do Haxe faz a terceira,
# e faz CALADO.
set -uo pipefail
cd "$(dirname "$0")/.."

for c in haxe node php; do
    command -v $c >/dev/null 2>&1 || { echo "$c ausente" >&2; exit 127; }
done

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
RUINS=0

# Compilar SEMPRE, e conferir o codigo. Uma compilacao que falha deixa a saida
# ANTERIOR no lugar, e os testes seguintes mediriam o binario velho -- foi o
# que quase aconteceu aqui: um `Float should be Int` passou despercebido porque
# o `node saida/haxe.js` continuou respondendo certo, com o arquivo de antes.
rm -f "$TMP/haxe.js"; rm -rf "$TMP/php_out"
if ! timeout 600 haxe -cp haxe -main View -js "$TMP/haxe.js" \
        > "$TMP/js.log" 2>&1; then
    echo "  FALHA  o alvo JS nao compila"
    head -4 "$TMP/js.log" | sed 's/^/         /'
    exit 1
fi
if ! timeout 600 haxe -cp haxe -main View -php "$TMP/php_out" \
        > "$TMP/php.log" 2>&1; then
    echo "  FALHA  o alvo PHP nao compila"
    head -4 "$TMP/php.log" | sed 's/^/         /'
    exit 1
fi

# Aviso nao e erro, mas tambem nao e silencio: a primeira versao usava
# `untyped __js__` e o compilador avisou que esta obsoleto.
if [ -s "$TMP/js.log" ] || [ -s "$TMP/php.log" ]; then
    echo "  o compilador avisou:"
    cat "$TMP/js.log" "$TMP/php.log" | head -4 | sed 's/^/         /'
fi

total() {  # $1 = comando..., le o json de $2
    "$@" 2>/dev/null \
        | grep -oE 'total</td><td class="valor">[^<]*' | sed 's/.*">//'
}

echo
echo "a referencia do projeto, pelos dois alvos"
echo

jsref=$(node "$TMP/haxe.js" dados/orcamento.json 2>/dev/null)
phpref=$(php "$TMP/php_out/index.php" dados/orcamento.json 2>/dev/null)
esperado=$(cat dados/esperado/view.html)

if [ "$jsref" = "$esperado" ]; then
    echo "  ok      o alvo JS e identico a referencia"
else
    echo "  FALHA   o alvo JS divergiu da referencia"; RUINS=$((RUINS + 1))
fi
if [ "$phpref" = "$esperado" ]; then
    echo "  ok      o alvo PHP e identico a referencia"
else
    echo "  FALHA   o alvo PHP divergiu da referencia"; RUINS=$((RUINS + 1))
fi
if [ "$jsref" = "$phpref" ]; then
    echo "  ok      e os dois alvos concordam entre si"
else
    echo "  FALHA   os dois alvos divergem entre si NA REFERENCIA"
    RUINS=$((RUINS + 1))
fi

echo
echo "e onde eles deixam de concordar -- um centavo de diferenca"
echo
printf '  %-14s %-22s %-22s\n' centavos "alvo JS" "alvo PHP"
printf '  %-14s %-22s %-22s\n' -------------- ---------------------- ----------------------

divergiu_abaixo=0
divergiu_acima=0
for v in 214748364799 214748364800; do
    printf '{"titulo":"t","linhas":[{"item":"a","categoria":"x","centavos":%s}]}' \
        "$v" > "$TMP/t.json"
    j=$(total node "$TMP/haxe.js" "$TMP/t.json")
    p=$(total php "$TMP/php_out/index.php" "$TMP/t.json")
    printf '  %-14s %-22s %-22s %s\n' "$v" "$j" "$p" \
        "$([ "$j" = "$p" ] && echo iguais || echo DIVERGEM)"
    if [ "$v" = 214748364799 ] && [ "$j" != "$p" ]; then divergiu_abaixo=1; fi
    if [ "$v" = 214748364800 ] && [ "$j" != "$p" ]; then divergiu_acima=1; fi
done

echo
if [ $divergiu_abaixo -eq 0 ] && [ $divergiu_acima -eq 1 ]; then
    echo "  ok      o limiar e exatamente R\$ 2.147.483.648,00"
    echo "          (Int32::MAX * 100 centavos, onde valor/100 passa do Int32)"
else
    echo "  FALHA   o limiar medido nao e o publicado"
    echo "          abaixo divergiu=$divergiu_abaixo, acima divergiu=$divergiu_acima"
    RUINS=$((RUINS + 1))
fi

# O sinal INVERTIDO e o ponto, nao a perda de precisao: uma entrada positiva
# produz um total negativo.
printf '{"titulo":"t","linhas":[{"item":"a","categoria":"x","centavos":214748364800}]}' \
    > "$TMP/t.json"
jneg=$(total node "$TMP/haxe.js" "$TMP/t.json")
case "$jneg" in
    -*) echo "  ok      e o alvo JS inverte o SINAL: $jneg de uma entrada positiva" ;;
    *)  echo "  FALHA   o alvo JS nao inverteu o sinal: $jneg"; RUINS=$((RUINS + 1)) ;;
esac

echo
echo "  O compilador PEGA O LITERAL e NAO PEGA O DADO:"
echo
echo "      erro(moeda(214748364800));"
echo "      View.hx:299: Float should be Int"
echo
echo "  Ele sabe que o numero nao cabe em Int, e diz. O MESMO valor chegando"
echo "  por haxe.Json.parse como Dynamic e atribuido a Int passa sem nenhuma"
echo "  conferencia -- e e esse o caminho que o main() usa, porque o dado vem"
echo "  de fora. Por isso a medicao acima passa pelo JSON."
echo
if [ $RUINS -eq 0 ]; then
    echo "  a medicao dos dois alvos confere"
else
    echo "  $RUINS falha(s)"
fi
exit $((RUINS > 0))
