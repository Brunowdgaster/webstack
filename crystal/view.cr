# view.cr -- a mesma view, em Crystal. O experimento controlado do projeto.
#
#     crystal build --release -o crystal/bin_view crystal/view.cr
#     ./crystal/bin_view dados/orcamento.json
#     ./crystal/bin_view --mostra-divergencia
#
# ## Por que esta linguagem, e por que AQUI
#
# Crystal tem a sintaxe do Ruby quase caractere por caractere, e um sistema de
# tipos estatico com inferencia, compilado para binario nativo. Entao colocar
# Crystal ao lado de `ruby/view.rb` neste projeto nao e "mais uma linguagem":
# e um EXPERIMENTO CONTROLADO.
#
# As outras comparacoes deste diretorio trocam sintaxe, biblioteca, runtime e
# tipos de uma vez -- se o PHP divergir do JavaScript, a causa pode ser
# qualquer uma das quatro. Aqui a sintaxe e a MESMA. O que diferir entre estes
# dois arquivos e, isolado, o sistema de tipos.
#
# ## O ACHADO: o Integer do Ruby e ilimitado, o Int32 do Crystal nao
#
# Medido, o mesmo codigo nas duas linguagens:
#
#     ruby    -e 'a = 2_000_000_000; puts a + a'    ->  4000000000
#     crystal -e 'a = 2_000_000_000; puts a + a'    ->  OverflowError
#
# O `Integer` do Ruby e de precisao arbitraria; o literal inteiro do Crystal e
# `Int32`, e `Int32::MAX` = 2_147_483_647. Em centavos, isso da
#
#     R$ 21.474.836,47
#
# Um orcamento acima disso FUNCIONA em Ruby e ESTOURA em Crystal. E o Crystal
# LEVANTA em vez de dar a volta -- `OverflowError`, nao o wraparound silencioso
# do C. Entre as tres respostas possiveis (promover, levantar, dar a volta), a
# unica indefensavel e a terceira, e nenhuma das duas linguagens a escolhe.
#
# Por isso este arquivo usa `Int64` de proposito, e `as_i64` e nao `as_i`:
#
#     JSON.parse(%({"n": 9000000000}))["n"].as_i     ->  OverflowError
#     JSON.parse(%({"n": 9000000000}))["n"].as_i64   ->  9000000000
#
# O `as_i` nao e "pegar o inteiro": e "pegar como Int32", e falha num valor que
# o JSON representa sem problema. Num projeto cujo p13 inteiro existe para
# mostrar que dinheiro em tipo errado da numero errado, escolher o tipo aqui e
# a decisao, nao um detalhe.
#
# ## O que o compilador do Crystal recusa do codigo Ruby
#
# O `ruby/view.rb` escreve, e funciona:
#
#     por_categoria[l['categoria']] = (por_categoria[l['categoria']] || 0) + ...
#
# O idioma `|| 0` existe porque no Ruby uma chave ausente devolve `nil`. No
# Crystal, `h["ausente"]` LEVANTA `KeyError` -- conferido --, e o `|| 0` nunca
# seria alcancado. A traducao correta e `fetch(k, 0_i64)`, que diz o que o
# codigo Ruby QUERIA dizer.
#
# Esse e o padrao do porte: o Crystal nao recusa o Ruby por ser diferente, ele
# recusa os lugares onde o Ruby dependia de `nil` como valor de dado.

require "json"
require "html"

RAIZ = File.dirname(File.dirname(Process.executable_path || __DIR__))

# ---------------------------------------------------------------------------
# O escape, caractere por caractere.
#
# Identico ao do ruby/view.rb, e de proposito: `gsub` com um Hash faz UMA
# passagem -- o casamento devolve a substituicao sem reprocessar o que ja foi
# escrito. E o que resolve o problema de ordem: escapar `<` antes de `&` daria
# `&amp;lt;`.
#
# Conferido que o `gsub(regex, hash)` do Crystal se comporta igual ao do Ruby.
# ---------------------------------------------------------------------------

MAPA_ESCAPE = {
  "&"  => "&amp;",
  "<"  => "&lt;",
  ">"  => "&gt;",
  "\"" => "&quot;",
  "'"  => "&#39;",
}

def escapa(texto : String) : String
  texto.gsub(/[&<>"']/, MAPA_ESCAPE)
end

# ---------------------------------------------------------------------------
# Dinheiro, de centavos inteiros.
#
# `Int64` em toda parte, nao `Int32`. Ver o achado no cabecalho: o limite do
# Int32 em centavos e R$ 21.474.836,47, e um orcamento colaborativo passar
# disso nao e hipotese remota.
#
# E nenhum ponto flutuante: `"%.2f" % (c / 100.0)` faria isto em uma linha e
# passaria por Float64 -- o que no p13-legacy-bridge foi MEDIDO perdendo um
# centavo. `divmod` mantem tudo em inteiro.
# ---------------------------------------------------------------------------

def milhar(numero : Int64) : String
  s = numero.to_s
  s.each_char.with_index.map do |c, i|
    (i > 0 && (s.size - i) % 3 == 0) ? ".#{c}" : c.to_s
  end.join
end

def moeda(centavos : Int64) : String
  negativo = centavos < 0
  inteiro, resto = centavos.abs.divmod(100)
  texto = "#{milhar(inteiro)},#{sprintf("%02d", resto)}"
  negativo ? "-#{texto}" : texto
end

# ---------------------------------------------------------------------------

def renderiza(dados : JSON::Any) : String
  linhas = [] of String

  linhas << %(<table class="orcamento">)
  linhas << "  <caption>#{escapa(dados["titulo"].as_s)}</caption>"
  linhas << "  <thead>"
  linhas << "    <tr><th>item</th><th>categoria</th><th>valor</th></tr>"
  linhas << "  </thead>"
  linhas << "  <tbody>"

  # O Hash do Crystal preserva a ordem de insercao, igual ao do Ruby, ao `Map`
  # do JavaScript e ao array associativo do PHP. Conferido -- e o que mantem o
  # rodape na ordem de primeira aparicao em vez de alfabetica.
  por_categoria = {} of String => Int64
  total = 0_i64

  dados["linhas"].as_a.each do |l|
    categoria = l["categoria"].as_s
    item = l["item"].as_s
    centavos = l["centavos"].as_i64

    linhas << %(    <tr class=") + escapa(categoria) + %(">) +
              "<td>" + escapa(item) + "</td>" +
              "<td>" + escapa(categoria) + "</td>" +
              %(<td class="valor">) + moeda(centavos) + "</td>" +
              "</tr>"

    # `fetch(k, 0_i64)` e nao `(h[k] || 0)`: no Crystal uma chave ausente
    # LEVANTA KeyError em vez de devolver nil, entao o idioma do Ruby nao
    # chegaria ao `|| 0`. Ver o cabecalho.
    por_categoria[categoria] = por_categoria.fetch(categoria, 0_i64) + centavos
    total += centavos
  end

  linhas << "  </tbody>"
  linhas << "  <tfoot>"

  por_categoria.each do |cat, soma|
    linhas << %(    <tr class="subtotal"><td colspan="2">subtotal ) +
              escapa(cat) + %(</td><td class="valor">) + moeda(soma) + "</td></tr>"
  end

  linhas << %(    <tr class="total"><td colspan="2">total</td>) +
            %(<td class="valor">) + moeda(total) + "</td></tr>"
  linhas << "  </tfoot>"
  linhas << "</table>"

  linhas.join("\n") + "\n"
end

# ---------------------------------------------------------------------------
# A comparacao com a biblioteca, como modo de execucao.
#
# O ruby/view.rb faz o mesmo com `CGI.escapeHTML`, e o php/view.php documenta
# que o `htmlspecialchars` escreve `&#039;`. Aqui a biblioteca e `HTML.escape`.
#
# O ponto nao e qual delas concorda: e que o CONTRATO escolheu `&#39;` antes de
# medir qualquer biblioteca, e por isso as tres implementacoes escrevem a
# funcao a mao. Depender da coincidencia seria depender de uma decisao de
# implementacao que pode mudar de versao -- e este modo existe para a
# afirmacao nao envelhecer em silencio.
# ---------------------------------------------------------------------------

def mostra_divergencia : Int32
  amostra = "'"
  da_biblioteca = HTML.escape(amostra)
  do_contrato = escapa(amostra)

  STDERR.puts "o apostrofo, pelas duas vias:"
  STDERR.puts "  HTML.escape           : #{da_biblioteca}"
  STDERR.puts "  escapa() deste arquivo: #{do_contrato}"

  if da_biblioteca == do_contrato
    STDERR.puts "  CONCORDAM -- e por acidente: o contrato escolheu antes de medir"
    0
  else
    STDERR.puts "  DIVERGEM -- o contrato foi escrito a mao, e e ele que vale"
    0
  end
end

# ---------------------------------------------------------------------------

if ARGV.includes?("--mostra-divergencia")
  exit mostra_divergencia
end

livres = ARGV.reject { |a| a.starts_with?("--") }
entrada = livres.first? || File.join(RAIZ, "dados", "orcamento.json")

unless File.exists?(entrada)
  STDERR.puts "nao achei #{entrada}"
  exit 66
end

dados = JSON.parse(File.read(entrada))

linhas_json = dados["linhas"]?
if linhas_json.nil? || linhas_json.as_a.empty?
  STDERR.puts "o orcamento nao tem linhas"
  exit 65
end

print renderiza(dados)
