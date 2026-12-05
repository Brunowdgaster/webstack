#!/usr/bin/env bash
# limite_inteiro.sh -- o experimento controlado: Ruby contra Crystal, com a
# sintaxe igual e o sistema de tipos diferente.
#
#     bash crystal/limite_inteiro.sh
#
# ## O que isto mede
#
# `ruby/view.rb` e `crystal/view.cr` sao quase o mesmo arquivo. As outras
# comparacoes deste projeto trocam sintaxe, biblioteca, runtime e tipos de uma
# vez -- se o PHP divergir do JavaScript, a causa pode ser qualquer uma das
# quatro. Aqui a sintaxe e a mesma, e o que diferir esta ISOLADO no tipo.
#
# A diferenca medida:
#
#     ruby    -e 'a = 2_000_000_000; puts a + a'   ->  4000000000
#     crystal -e 'a = 2_000_000_000; puts a + a'   ->  OverflowError
#
# O `Integer` do Ruby e de precisao arbitraria; o literal inteiro do Crystal e
# `Int32`, e `Int32::MAX` = 2_147_483_647 -- em centavos, R$ 21.474.836,47.
#
# ## E por que isso nao e um detalhe de tipo
#
# O `view.cr` escolheu `Int64` e `as_i64`. Este script prova que a escolha
# CARREGA PESO, gerando um mutante que a desfaz -- e o mutante tem de falhar.
#
# Sem essa prova, a escolha de tipo seria uma afirmacao no comentario: "usei
# Int64 porque Int32 nao bastaria". O portfolio ja descartou tres mutacoes
# incapazes de mutar, e uma guarda que casava a propria documentacao.
set -uo pipefail
cd "$(dirname "$0")/.."

command -v crystal >/dev/null 2>&1 || { echo "crystal ausente" >&2; exit 127; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
RUINS=0

echo
echo "o limite do Int32, em centavos"
printf '  Int32::MAX = %s centavos = R$ %s\n' 2147483647 "21.474.836,47"
echo

# Um orcamento com uma linha ACIMA do limite do Int32, e outra que faz a soma
# passar dele por outro caminho. Os valores sao escolhidos para que:
#   * a linha sozinha ja estoure Int32;
#   * e o TOTAL tambem, caso alguem "consertasse" so a leitura.
cat > "$TMP/grande.json" <<'EOF'
{
  "titulo": "Orcamento acima do limite do Int32",
  "linhas": [
    {"item": "terreno", "categoria": "imovel", "centavos": 3000000000},
    {"item": "obra", "categoria": "imovel", "centavos": 1500000000}
  ]
}
EOF

echo "a mesma entrada, nas duas linguagens de sintaxe igual"
echo

if ! command -v ruby >/dev/null 2>&1; then
    echo "  pulado  ruby ausente"
else
    if ruby ruby/view.rb "$TMP/grande.json" > "$TMP/rb.html" 2>"$TMP/rb.err"; then
        printf '  ok      Ruby renderiza: %s\n' \
            "$(grep -oE 'total</td><td class="valor">[^<]*' "$TMP/rb.html" \
               | sed 's/.*">//')"
    else
        echo "  FALHA   o Ruby falhou, e ele nao tem limite de inteiro"
        head -2 "$TMP/rb.err" | sed 's/^/          /'
        RUINS=$((RUINS + 1))
    fi
fi

if [ ! -x crystal/bin_view ]; then
    timeout 600 crystal build --release -o crystal/bin_view crystal/view.cr \
        > /dev/null 2>&1
fi

if ./crystal/bin_view "$TMP/grande.json" > "$TMP/cr.html" 2>"$TMP/cr.err"; then
    printf '  ok      Crystal com Int64 renderiza: %s\n' \
        "$(grep -oE 'total</td><td class="valor">[^<]*' "$TMP/cr.html" \
           | sed 's/.*">//')"
else
    echo "  FALHA   o Crystal com Int64 falhou"
    head -3 "$TMP/cr.err" | sed 's/^/          /'
    RUINS=$((RUINS + 1))
fi

if [ -s "$TMP/rb.html" ] && [ -s "$TMP/cr.html" ]; then
    if cmp -s "$TMP/rb.html" "$TMP/cr.html"; then
        echo "  ok      e os dois HTML sao IDENTICOS byte a byte"
    else
        echo "  FALHA   os dois HTML divergem acima do limite do Int32"
        diff "$TMP/rb.html" "$TMP/cr.html" | head -4 | sed 's/^/          /'
        RUINS=$((RUINS + 1))
    fi
fi

echo
echo "o mutante: Int64 trocado por Int32, que TEM de falhar"
echo

# GERADO por substituicao, nao versionado: um view_int32.cr commitado ficaria
# defasado na primeira mudanca do view.cr, e um mutante defasado pode passar a
# falhar por outro motivo -- ou a nao falhar por nenhum.
python3 - crystal/view.cr "$TMP/mut.cr" <<'PY'
import sys
orig, destino = sys.argv[1], sys.argv[2]
s = open(orig, encoding="utf-8").read()
# So no CODIGO: as ocorrencias em comentario explicam o achado e trocar nelas
# nao muda comportamento nenhum -- seria um mutante que mede a prosa.
linhas = s.split(chr(10))
trocas = 0
for i, l in enumerate(linhas):
    nu = l.lstrip()
    if nu.startswith("#"):
        continue
    novo = l.replace("as_i64", "as_i").replace("Int64", "Int32") \
            .replace("0_i64", "0")
    if novo != l:
        linhas[i] = novo
        trocas += 1
if trocas == 0:
    sys.stderr.write("o mutante nao mutou: as ancoras de tipo mudaram" + chr(10))
    sys.exit(2)
open(destino, "w", encoding="utf-8", newline=chr(10)).write(chr(10).join(linhas))
print("  (trocas no codigo: %d)" % trocas)
PY
if [ $? -ne 0 ]; then
    echo "  FALHA   nao consegui gerar o mutante"
    exit 2
fi

if ! timeout 600 crystal build -o "$TMP/bin_mut" "$TMP/mut.cr" \
        > "$TMP/mut.log" 2>&1; then
    # Recusar em TEMPO DE COMPILACAO tambem e deteccao, e e melhor ainda.
    echo "  ok      o mutante com Int32 nao COMPILA (detectado antes de rodar)"
    grep -oE 'Error:.*' "$TMP/mut.log" | head -2 | sed 's/^/          /'
elif "$TMP/bin_mut" "$TMP/grande.json" > /dev/null 2>"$TMP/mut.err"; then
    echo "  FALHA   o mutante com Int32 ACEITOU o orcamento grande"
    echo "          a escolha de Int64 no view.cr nao esta carregando peso"
    RUINS=$((RUINS + 1))
else
    printf '  ok      o mutante com Int32 falha em execucao: %s\n' \
        "$(grep -oE '(OverflowError|Overflow|Arithmetic overflow)[^(]*' \
           "$TMP/mut.err" | head -1)"
    head -1 "$TMP/mut.err" | sed 's/^/          /'
fi

echo
echo "  O Crystal LEVANTA em vez de dar a volta. Entre as tres respostas"
echo "  possiveis ao estouro -- promover (Ruby), levantar (Crystal) e dar a"
echo "  volta (C) -- a unica indefensavel e a terceira, e nenhuma das duas"
echo "  linguagens deste par a escolhe."
echo
if [ $RUINS -eq 0 ]; then
    echo "  o experimento controlado confere"
else
    echo "  $RUINS falha(s)"
fi
exit $((RUINS > 0))
