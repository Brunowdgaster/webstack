#!/usr/bin/env ruby
# frozen_string_literal: true

# view.rb — a mesma view, em Ruby. O painel administrativo.
#
#     ruby ruby/view.rb dados/orcamento.json
#     ruby ruby/view.rb --mostra-divergencia
#
# ## Por que Ruby está aqui
#
# Porque é onde Rails ainda entrega mais rápido que qualquer alternativa: um
# painel administrativo com CRUD, autenticação e relatórios. O plano deste
# projeto reserva esse papel para ele.
#
# E porque Ruby é a linguagem que mais acredita em expressividade — o mesmo
# laço em Ruby idiomático é mais curto que em qualquer outra implementação
# deste diretório. Vale medir isso num projeto que compara linguagens.
#
# ## A divergência de escape, do outro lado
#
# O `php/view.php` documenta que `htmlspecialchars` do PHP escreve `&#039;`.
# O Ruby escreve `&#39;`:
#
#     CGI.escapeHTML("'")  ->  &#39;
#
# **O Ruby concorda com o contrato e o PHP não** — e isso é acidente, não
# virtude. O contrato escolheu `&#39;` antes de medir as duas bibliotecas, e
# por isso a função abaixo também é escrita à mão: depender da coincidência
# seria depender de uma decisão de implementação que pode mudar de versão.
#
# `--mostra-divergencia` executa a comparação, para a afirmação não envelhecer
# em silêncio.

require 'json'
require 'cgi'

RAIZ = File.dirname(__dir__)

# ---------------------------------------------------------------------------
# O escape, caractere por caractere.
#
# `gsub` com um Hash faz UMA passagem: o bloco recebe cada correspondência e
# devolve a substituição, sem reprocessar o que já foi escrito. É o que
# resolve o problema de ordem -- escapar `<` antes de `&` daria `&amp;lt;`.
# ---------------------------------------------------------------------------

MAPA_ESCAPE = {
  '&' => '&amp;',
  '<' => '&lt;',
  '>' => '&gt;',
  '"' => '&quot;',
  "'" => '&#39;'
}.freeze

def escapa(texto)
  texto.gsub(/[&<>"']/, MAPA_ESCAPE)
end

# ---------------------------------------------------------------------------
# Dinheiro, de centavos inteiros.
#
# `format('%.2f', c / 100.0)` faria isto em uma linha e passaria por FLOAT --
# o que no p13-legacy-bridge foi medido perdendo um centavo. `divmod` mantém
# tudo em Integer, que em Ruby é de precisão arbitrária.
# ---------------------------------------------------------------------------

def milhar(numero)
  s = numero.to_s
  s.each_char.with_index.map do |c, i|
    (i.positive? && ((s.length - i) % 3).zero?) ? ".#{c}" : c
  end.join
end

def moeda(centavos)
  negativo = centavos.negative?
  inteiro, resto = centavos.abs.divmod(100)
  texto = "#{milhar(inteiro)},#{format('%02d', resto)}"
  negativo ? "-#{texto}" : texto
end

# ---------------------------------------------------------------------------

def renderiza(dados)
  linhas = []

  linhas << '<table class="orcamento">'
  linhas << "  <caption>#{escapa(dados['titulo'])}</caption>"
  linhas << '  <thead>'
  linhas << '    <tr><th>item</th><th>categoria</th><th>valor</th></tr>'
  linhas << '  </thead>'
  linhas << '  <tbody>'

  # Hash do Ruby preserva a ordem de inserção desde a 1.9, igual ao `Map` do
  # JavaScript e ao array associativo do PHP. É o que mantém o rodapé na ordem
  # de primeira aparição em vez de alfabética.
  por_categoria = {}
  total = 0

  dados['linhas'].each do |l|
    linhas << '    <tr class="' + escapa(l['categoria']) + '">' \
              '<td>' + escapa(l['item']) + '</td>' \
              '<td>' + escapa(l['categoria']) + '</td>' \
              '<td class="valor">' + moeda(l['centavos']) + '</td>' \
              '</tr>'

    por_categoria[l['categoria']] = (por_categoria[l['categoria']] || 0) + l['centavos']
    total += l['centavos']
  end

  linhas << '  </tbody>'
  linhas << '  <tfoot>'

  por_categoria.each do |cat, soma|
    linhas << '    <tr class="subtotal"><td colspan="2">subtotal ' +
              escapa(cat) + '</td><td class="valor">' + moeda(soma) + '</td></tr>'
  end

  linhas << '    <tr class="total"><td colspan="2">total</td>' \
            '<td class="valor">' + moeda(total) + '</td></tr>'
  linhas << '  </tfoot>'
  linhas << '</table>'

  "#{linhas.join("\n")}\n"
end

# ---------------------------------------------------------------------------
# A comparação com a biblioteca, como modo de execução.
# ---------------------------------------------------------------------------

def mostra_divergencia
  amostra = "'"
  da_biblioteca = CGI.escapeHTML(amostra)
  do_contrato = escapa(amostra)

  warn 'o apostrofo, pelas duas vias:'
  warn "  CGI.escapeHTML        : #{da_biblioteca}"
  warn "  escapa() deste arquivo: #{do_contrato}"

  if da_biblioteca == do_contrato
    warn '  CONCORDAM -- e por acidente: o contrato escolheu antes de medir'
    0
  else
    warn '  DIVERGEM -- o CONTRATO.md precisa ser revisto'
    1
  end
end

# ---------------------------------------------------------------------------

if ARGV.include?('--mostra-divergencia')
  exit mostra_divergencia
end

livres = ARGV.reject { |a| a.start_with?('--') }
entrada = livres.first || File.join(RAIZ, 'dados', 'orcamento.json')

unless File.exist?(entrada)
  warn "nao achei #{entrada}"
  exit 66
end

dados = JSON.parse(File.read(entrada))

if dados['linhas'].nil? || dados['linhas'].empty?
  warn 'o orcamento nao tem linhas'
  exit 65
end

print renderiza(dados)
