# view.coffee — a mesma view, em CoffeeScript. O arquivo ARQUEOLOGICO.
#
#     coffee -c -o coffee/build coffee/view.coffee && node coffee/build/view.js
#
# ## Por que um arquivo em CoffeeScript, em 2026
#
# Porque contexto historico tambem e dominio, e porque a historia do
# CoffeeScript e a historia de como o JavaScript melhorou.
#
# Em 2010 o JavaScript nao tinha: classe, arrow function, destructuring,
# template string, default de parametro, spread, `for...of`, nem `let`. O
# CoffeeScript tinha todos, compilando para o ES3 que os navegadores rodavam.
# Em 2012 ele estava em tudo -- inclusive no Rails, por padrao.
#
# E foi exatamente por isso que ele morreu: o ES2015 absorveu quase tudo o que
# ele oferecia, e a vantagem virou custo. Um passo de compilacao, um mapa de
# fonte, e uma sintaxe que ninguem mais aprendia.
#
# ## O que ficou dele
#
# Olhe o codigo abaixo e compare com `js/view.js`. O que o CoffeeScript fazia
# e que o JavaScript de hoje FAZ:
#
#   `->` e `=>`                  virou arrow function
#   `if x then a else b`         virou operador ternario (ja existia)
#   interpolacao "#{x}"          virou template string `${x}`
#   `for k, v of obj`            virou Object.entries + for...of
#   `a ? b`                      virou `a ?? b`, no ES2020
#   `a?.b`                       virou optional chaining, no ES2020
#
# Duas das seis entraram no padrao DEZ ANOS depois. O `?` do CoffeeScript para
# "se existir" e o antepassado direto do `??` e do `?.`, e isso e influencia
# de linguagem, nao coincidencia.
#
# O que NAO entrou, e que ainda e so dele: indentacao significativa, retorno
# implicito em toda funcao, e `unless`.
#
# ## A prova de que ele ainda funciona
#
# Esta implementacao produz HTML byte a byte identico ao da referencia. Uma
# linguagem "morta" que compila e roda em 2026 com uma ferramenta de 2 MB.

MAPA =
  '&': '&amp;'
  '<': '&lt;'
  '>': '&gt;'
  '"': '&quot;'
  "'": '&#39;'

# Retorno implicito: a ultima expressao e o valor. Em JavaScript isso exige
# `return`, e esquece-lo e um bug comum -- aqui e impossivel.
escapa = (s) ->
  fora = ''
  # `for c in s` itera os CARACTERES de uma string em CoffeeScript, o que no
  # JavaScript de 2010 exigia indice. Hoje e `for...of`.
  fora += (MAPA[c] ? c) for c in s
  fora

milhar = (n) ->
  s = String n
  fora = ''
  for i in [0...s.length]
    fora += '.' if i > 0 and (s.length - i) % 3 is 0
    fora += s[i]
  fora

moeda = (centavos) ->
  negativo = centavos < 0
  abs = Math.abs centavos
  resto = String(abs % 100).padStart 2, '0'
  texto = "#{milhar Math.trunc abs / 100},#{resto}"
  if negativo then "-#{texto}" else texto

renderiza = (dados) ->
  linhas = []

  linhas.push '<table class="orcamento">'
  linhas.push "  <caption>#{escapa dados.titulo}</caption>"
  linhas.push '  <thead>'
  linhas.push '    <tr><th>item</th><th>categoria</th><th>valor</th></tr>'
  linhas.push '  </thead>'
  linhas.push '  <tbody>'

  porCategoria = new Map()
  total = 0

  for l in dados.linhas
    linhas.push '    <tr class="' + escapa(l.categoria) + '">' +
      "<td>#{escapa l.item}</td>" +
      "<td>#{escapa l.categoria}</td>" +
      "<td class=\"valor\">#{moeda l.centavos}</td>" +
      '</tr>'
    porCategoria.set l.categoria, (porCategoria.get(l.categoria) ? 0) + l.centavos
    total += l.centavos

  linhas.push '  </tbody>'
  linhas.push '  <tfoot>'

  for [cat, soma] from porCategoria
    linhas.push '    <tr class="subtotal"><td colspan="2">subtotal ' +
      escapa(cat) + "</td><td class=\"valor\">#{moeda soma}</td></tr>"

  linhas.push '    <tr class="total"><td colspan="2">total</td>' +
    "<td class=\"valor\">#{moeda total}</td></tr>"
  linhas.push '  </tfoot>'
  linhas.push '</table>'

  linhas.join('\n') + '\n'

# ---------------------------------------------------------------------------

fs = require 'fs'
path = require 'path'

raiz = path.dirname path.dirname __dirname
args = process.argv[2..]
entrada = (args.filter (a) -> not a.startsWith '--')[0] ?
  path.join raiz, 'dados', 'orcamento.json'

unless fs.existsSync entrada
  process.stderr.write "nao achei #{entrada}\n"
  process.exitCode = 66
else
  dados = JSON.parse fs.readFileSync entrada, 'utf8'
  if not dados.linhas or dados.linhas.length is 0
    process.stderr.write 'o orcamento nao tem linhas\n'
    process.exitCode = 65
  else
    process.stdout.write renderiza dados
    process.exitCode = 0
