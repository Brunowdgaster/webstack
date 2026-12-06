# webstack — a mesma view, byte a byte, em N linguagens

<!-- APRESENTACAO: gerado por p12-toolbelt/lua/apresenta.lua -->

## Sobre este repositório — **P04 de 14**

### O que este projeto faz

**A mesma página da web, gerada por catorze linguagens diferentes.**

A página é simples de propósito: uma **tabela de orçamento**, com itens,
valores e um total. O que não é simples é a exigência — as catorze versões têm
de produzir um resultado **idêntico caractere por caractere**.

Isso parece burocracia, e é justamente o contrário: é onde as diferenças
aparecem. Cada linguagem arredonda, formata número e trata texto do seu jeito,
e essas escolhas ficam invisíveis até duas delas discordarem.

Uma delas discordou. O achado está documentado: a mesma fonte, compilada para
dois destinos, passa a devolver um total **negativo** a partir de um valor
exato — de uma entrada positiva.

### Por que ele existe

Este é o **projeto P04 — `webstack`**, o quarto de **catorze projetos** de um portfólio
cuja finalidade é demonstrar domínio do **maior número possível de
linguagens de programação** — hoje **102 linguagens distintas**, e cada
uma **verificada por execução**, não por aparecer numa lista.

São catorze projetos em **quinze repositórios**: o décimo quinto é o **índice**, que guarda o
plano, o ambiente e a contagem do conjunto — e não é um projeto.

O que isso quer dizer, concretamente: nenhuma linguagem entra na contagem
por ter um arquivo no repositório. Ela entra quando existe uma suíte que a
**roda** e compara o resultado com uma referência independente — e quando
essa suíte passa na integração contínua, numa máquina limpa. São
**121 de 132** itens feitos no conjunto.

O índice — o plano dos catorze projetos, o ambiente completo e a contagem
auditável — está em
**[poliglota](https://github.com/Brunowdgaster/poliglota)**, onde este repositório
aparece como **P04**.

### As catorze linguagens deste projeto

- **CSS**
- **CoffeeScript**
- **Crystal**
- **Dart**
- **Elm**
- **GraphQL**
- **HTML**
- **Haxe**
- **JavaScript**
- **PHP**
- **PureScript**
- **Ruby**
- **Sass**
- **TypeScript**

### As ferramentas usadas, e por quê

A mesma *view* HTML gerada em catorze linguagens, e comparada com `cmp`.
As ferramentas foram escolhidas para cobrir **modelos de execução
diferentes** sobre a mesma tarefa: `php-cli` e `ruby` (interpretados),
`crystal` (compilado com a sintaxe de Ruby), `python3-venv`, Node pela ação
oficial, Dart pela `dart-lang/setup-dart`, e o **Haxe**, que compila *uma*
fonte para **dois alvos** (JavaScript e PHP). O `php-mbstring` existe porque
o alvo PHP do Haxe o exige — e o compilador sai com código 0 sem avisar que
falta.

O Haxe é a ferramenta que mais rendeu: ele devia provar "escreva uma vez,
rode em qualquer lugar", e **provou o contrário**, com número.

Toda ferramenta instalada para este portfólio está registrada no
**[AMBIENTE.md](https://github.com/Brunowdgaster/poliglota/blob/main/AMBIENTE.md)**
do índice — com versão, tamanho em disco, **o comando que a desinstala**
e o motivo de ela existir. **Nada foi pago**: a regra declarada do
portfólio é usar apenas o que é gratuito e sem cadastro.

### Como foi desenvolvido

Catorze implementações, uma referência, e igualdade **byte a byte** — sem
tolerância, porque HTML ou bate ou não bate.

E o achado foi onde elas **deixam** de bater: o alvo JavaScript do Haxe
compila `Std.int` para `x | 0`, que é uma operação de **32 bits**, e a partir
de **214.748.364.800 centavos** ele inverte o sinal — uma entrada positiva
produz um total **negativo**, em silêncio, enquanto o alvo PHP acerta. Um
centavo abaixo, os dois concordam. O limiar está medido num script que falha
nas duas direções.

O método é o mesmo nos catorze repositórios: **a afirmação
vem sempre com o comando que a verifica**. Quando uma ferramenta falta, a
suíte diz `pulado` em vez de passar em silêncio — e a variável de
ambiente **`P04_EXIGE=1`** transforma pulo em falha, que é o modo que a
integração contínua usa. *Verde porque a ferramenta faltou* não é verde.

<!-- FIM APRESENTACAO -->

Uma tabela de orçamento renderizada por **JavaScript, TypeScript,
CoffeeScript, PHP, Ruby, Crystal e Haxe** — com o HTML comparado por `cmp` — mais a folha de
estilo em **Sass/CSS** e o contrato de dados em **GraphQL**.

> **Status: 14 linguagens (as 12 previstas mais Crystal e Haxe), com 39
> verificações.** Onze implementações da mesma view produzem HTML **byte a
> byte idêntico**.

## A tese

**O navegador não liga para a linguagem.** Cinco implementações produzem o
mesmo HTML, byte a byte, e qualquer diferença é ou um defeito, ou uma decisão
que o contrato não fixou.

```
  ok    PHP: idêntico à referência, byte a byte
  ok    Ruby: idêntico à referência, byte a byte
  ok    TypeScript: idêntico à referência, byte a byte
  ok    CoffeeScript: idêntico à referência, byte a byte
  ok    Elm: idêntico à referência, byte a byte
  ok    PureScript: idêntico à referência, byte a byte
  ok    Dart: idêntico à referência, byte a byte
```

**Oito linguagens, quatro paradigmas de tipagem, uma saída.**

O que o contrato fixa, e por quê, está em **[CONTRATO.md](CONTRATO.md)**.

## O achado: as bibliotecas de escape não concordam

Esta é a parte que torna o projeto mais que uma lista de linguagens.

Cada linguagem tem escape de HTML na biblioteca padrão, e elas produzem
**textos diferentes para a mesma entidade**:

| caractere | o contrato exige | `htmlspecialchars` (PHP) | `CGI.escapeHTML` (Ruby) |
|---|---|---|---|
| `'` | `&#39;` | **`&#039;`** | `&#39;` |

O PHP escreve com zero à esquerda. **O navegador renderiza os dois igual, e
nada avisa** — mas num projeto que compara byte a byte, é divergência.

E a medição está no código, não no texto:

```
$ php php/view.php --mostra-divergencia
o apostrofo, pelas duas vias:
  htmlspecialchars(ENT_QUOTES) : &#039;
  escapa() deste arquivo       : &#39;
  DIVERGEM, como o CONTRATO.md documenta

$ ruby ruby/view.rb --mostra-divergencia
  CGI.escapeHTML        : &#39;
  escapa() deste arquivo: &#39;
  CONCORDAM -- e por acidente: o contrato escolheu antes de medir
```

Os dois modos são **executados pela suíte**: uma afirmação sobre
comportamento de biblioteca que não executa envelhece em silêncio.

> Por isso as cinco implementações escrevem a função de escape **à mão**.
> Trocar uma função de biblioteca por cinco substituições parece retrocesso e
> é o oposto: a biblioteca resolve *"escapar"*, e o contrato precisa de
> *"escapar **assim**"*.

E o Ruby concordar é **acidente, não virtude** — o contrato escolheu `&#39;`
antes de medir as duas bibliotecas. Depender da coincidência seria depender de
uma decisão de implementação que pode mudar de versão.

## E o dinheiro nunca passa por `float`

Os dados guardam `centavos: 123456`, e a view imprime `1.234,56`. Nenhuma
implementação usa `Intl.NumberFormat`, `number_format` ou `'%.2f' %` — as
três dão resultados diferentes, e todas passam o valor por ponto flutuante.

```
inteiro = centavos / 100   (divisão inteira)
resto   = centavos % 100
texto   = milhar(inteiro) + "," + dois_digitos(resto)
```

É a mesma lição que o [`p13-legacy-bridge`](https://github.com/Brunowdgaster/legacy-bridge)
mediu: lá, trocar `decimal` por `double` na mesma regra **perdeu um centavo**
em 2 de 14 contas.

## O que cada linguagem prova aqui

### TypeScript: quatro bugs, com o código do erro

O plano diz que TS "precisa estar lá e ser excelente" porque é o mainstream.
Verdade — e num projeto que compara linguagens isso não basta.

`ts/tipos_pegam.ts.erro` tem quatro bugs que o JavaScript aceitaria em
silêncio, e a suíte verifica que o `tsc` **recusa cada um, com o código**:

```
  ok    o tsc recusa os quatro bugs, com os códigos esperados
        error TS18048 error TS2322 error TS2345 error TS2561
```

| código | o bug | o que o JS faria |
|---|---|---|
| `TS2322` | `centavos: '250000'` (string) | a soma **concatena**, e o total sai `"250000879012990…"` |
| `TS2561` | `categoira` em vez de `categoria` | `undefined` na classe CSS, e a linha perde o estilo |
| `TS2345` | argumentos na ordem trocada | escape rodando sobre número, moeda sobre texto |
| `TS18048` | campo opcional usado sem checar | `"undefined"` no HTML |

A primeira versão deste README dizia `TS2551`. Os códigos foram **medidos
compilando o arquivo**: `TS2551` é para propriedade inexistente em *acesso*;
para excesso de propriedade em literal de objeto é `TS2561`, e ele vem com a
sugestão do nome certo.

**E o limite do TypeScript está declarado no código:** o `as Orcamento` sobre
`JSON.parse` é uma *afirmação*, não uma verificação. O tipo protege o código,
não a fronteira de entrada — e é por isso que o esquema GraphQL existe.

### CoffeeScript: o arquivo arqueológico

Em 2010 o JavaScript não tinha classe, arrow function, destructuring, template
string, default de parâmetro, spread, `for...of` nem `let`. O CoffeeScript
tinha todos, compilando para o ES3 que os navegadores rodavam. Em 2012 estava
em tudo — inclusive no Rails, por padrão.

E morreu por isso: o ES2015 absorveu quase tudo, e a vantagem virou custo.

| o que o CoffeeScript fazia | onde foi parar |
|---|---|
| `->` e `=>` | arrow function, ES2015 |
| interpolação `"#{x}"` | template string, ES2015 |
| `for k, v of obj` | `Object.entries` + `for...of` |
| **`a ? b`** | **`a ?? b`, ES2020** |
| **`a?.b`** | **optional chaining, ES2020** |

As duas últimas entraram no padrão **dez anos depois**. O `?` do CoffeeScript
é o antepassado direto do `??` e do `?.` — isso é influência de linguagem, não
coincidência.

O que ainda é só dele: indentação significativa, retorno implícito em toda
função, e `unless`.

E ele **ainda funciona**: a implementação produz HTML byte a byte idêntico, com
uma ferramenta de 2 MB.

### PHP: o legado honesto, e o padrão *strangler-fig*

O plano descreve um módulo PHP "sendo estrangulado" — o padrão em que o
sistema novo cresce em volta do antigo até substituí-lo, **sem nunca haver um
dia de virada**.

Para esse padrão funcionar, o módulo antigo e o novo têm de produzir a mesma
saída durante a transição. É exatamente o que a suíte prova.

E PHP 8.5 não é o PHP de 2005: `declare(strict_types=1)`, tipos declarados,
`match`, `intdiv`, `str_starts_with`. Este arquivo usa todos.

### Sass: e a decisão honesta de que ele não se paga aqui

`css/orcamento.css` é **gerado** do SCSS e commitado — o mesmo arranjo dos
`.sb3` do `p14-first-code`: o artefato está no repositório porque é o que o
navegador carrega, e um teste garante que ele não ficou velho.

O que o Sass dá e o CSS de 2026 **já tem**: variáveis (`var(--x)`, desde 2017)
e cálculo (`calc()`, desde 2012).

O que ele dá e o CSS **ainda não tem**: `@mixin`, `@each`, `@for`.

> **Para esta folha, de 40 linhas, o Sass não se paga.** Ele está aqui porque
> o plano pede a linguagem, e porque o `@each` do rodapé é a única construção
> sem equivalente — e a suíte verifica que ela ainda gera as duas regras de
> categoria.

Dizer isso é mais útil que fingir que toda ferramenta se justifica.

### GraphQL: o contrato, e a divisão de trabalho com o TypeScript

É a única peça que **não renderiza nada**. Ela resolve o limite declarado em
`ts/view.ts`:

| | valida o quê | quando |
|---|---|---|
| **GraphQL** | o que **entra** | em execução, no servidor |
| **TypeScript** | o que o código **faz** com isso | em compilação |

Não é redundância, é divisão de trabalho. E `scalar Centavos` dá nome à
unidade onde o erro aconteceria — um `Int` chamado `valor` aceita reais,
centavos e milhares com o mesmo tipo.

## As quatro vias tipadas, lado a lado

O plano pede três front-ends em paradigmas diferentes. Com o TypeScript são
quatro, e tê-las resolvendo **o mesmo problema** é mais informativo que
qualquer tabela de comparação:

| | compila para | tipos | efeitos |
|---|---|---|---|
| **TypeScript** | JS, **apagando os tipos** | estruturais, em compilação | livres |
| **Elm** | JS, com runtime próprio | nominais, união fechada | **só por `Cmd`/`port`** |
| **PureScript** | JS, com runtime próprio | nominais, **classes de tipo** | `Effect a`, em qualquer função |
| **Dart** | **JS, Wasm, ARM ou x64 nativo** | nominais, `sound null safety` | livres |

### A diferença apareceu no código, não na tabela

**O Elm precisou de um `roda.js`.** Ele não tem acesso a arquivo nem a stdout
— por construção, não por falta. Toda comunicação com o mundo passa por
*flags* (entrada) e *ports* (saída), e o harness em JavaScript é o outro lado
dessas duas.

**O PureScript não precisou de nenhum.** Ele tem `Effect`, e lê o arquivo
sozinho.

Isso é vantagem do PureScript? Para este projeto, sim. Para a garantia do Elm,
é exatamente **o preço dela**: o Elm não pode fazer efeito arbitrário *porque*
o compilador quer poder afirmar que não há exceção vinda de código Elm.

> As duas posições são defensáveis. Tê-las lado a lado, resolvendo o mesmo
> problema, é o que este projeto tem a oferecer que uma tabela não tem.

### E os três resolveram o mesmo problema de ordem de três formas

Os subtotais saem na ordem de **primeira aparição**, não alfabética. Isso é
grátis em JavaScript, PHP, Ruby e Dart — o `Map`/`LinkedHashMap` deles
preserva inserção.

**Elm e PureScript tiveram de manter a ordem à mão**, com uma lista de chaves
ao lado do dicionário, porque os `Dict` deles são **ordenados por chave**.

E "grátis" ali significa *"por uma decisão de implementação que o contrato não
deveria depender"*. O trabalho extra do Elm e do PureScript é o preço de não
depender dela.

### `sound null safety` do Dart, e o que "sound" significa

Em Dart, `String` **não pode** ser nulo e `String?` pode — e o adjetivo é
técnico: o compilador pode **confiar** na ausência de nulo para otimizar,
porque não há escapatória em execução.

Compare com o `strictNullChecks` do TypeScript, que é **apagado na
compilação**: um `as` ou um `any` fura a garantia, e o JavaScript gerado não
sabe de nada. É a mesma diferença que o `as Orcamento` declara.

## O FFI do PureScript: compilou e quebrou em execução

A fronteira com JavaScript é onde a garantia termina em todas as quatro — e o
PureScript mostrou isso da forma mais didática possível.

A primeira versão do FFI fabricava o construtor do lado JavaScript:

```js
categoria = { tag: 'Fixo' };   // compila, e QUEBRA
```

```
Error: Failed pattern match at Main (line 55...): Object
```

**O PureScript representa construtor nulário como um singleton próprio**, e o
`case` do outro lado não reconhece um objeto anônimo. O compilador não tinha
como saber: a assinatura do `foreign import` é uma **promessa que ele
acredita**.

A correção é passar os construtores **para dentro** do FFI, como argumentos —
igual ao `Left` e `Right` que já estavam lá:

```purescript
foreign import decodificaOrcamento
  :: String
  -> (String -> Either String Orcamento)
  -> (Orcamento -> Either String Orcamento)
  -> Categoria
  -> Categoria
  -> Effect (Either String Orcamento)
```

> A lição do FFI, aqui e em qualquer linguagem: **a fronteira não é
> verificada, então ela tem de ser estreita.** Passar os construtores em vez
> de imitá-los é o que a mantém assim.

## Os dados forçam o escape

`dados/orcamento.json` inclui, de propósito, uma linha chamada

```
Café <orgânico> & "especial" 'barato'
```

Ela exercita os cinco caracteres de uma vez, mais acento UTF-8. Uma suíte que
só usasse nomes simples passaria sem testar escape nenhum.

## `crystal/` — o experimento **controlado** do projeto

As outras comparações deste diretório trocam **sintaxe, biblioteca, runtime e
tipos de uma vez**. Se o PHP divergir do JavaScript, a causa pode ser qualquer
uma das quatro.

Crystal tem a sintaxe do Ruby **quase caractere por caractere**, com um sistema
de tipos estático e compilação para binário nativo. Então `crystal/view.cr` ao
lado de `ruby/view.rb` **isola o sistema de tipos como única variável** — é a
comparação que o resto do projeto não consegue fazer.

O HTML saiu idêntico à referência na primeira execução.

### O achado: o `Integer` do Ruby é ilimitado, o `Int32` do Crystal não

```console
$ ruby    -e 'a = 2_000_000_000; puts a + a'
4000000000
$ crystal -e 'a = 2_000_000_000; puts a + a'
OverflowError
```

`Int32::MAX` = 2 147 483 647. **Em centavos, R$ 21.474.836,47.** Um orçamento
acima disso funciona em Ruby e estoura em Crystal.

E o mesmo vale na leitura do JSON — o que torna a escolha do método uma
decisão, e não um detalhe:

```console
JSON.parse(%({"n": 9000000000}))["n"].as_i      ->  OverflowError
JSON.parse(%({"n": 9000000000}))["n"].as_i64    ->  9000000000
```

O `as_i` **não** é "pegar o inteiro": é "pegar como `Int32`", e falha num valor
que o JSON representa sem problema nenhum.

### A escolha de `Int64` é provada por um mutante

Sem prova, "usei `Int64` porque `Int32` não bastaria" seria uma afirmação num
comentário. [`crystal/limite_inteiro.sh`](crystal/limite_inteiro.sh) gera um
mutante que troca `Int64`→`Int32` e `as_i64`→`as_i` **só nas linhas de
código** — nunca nos comentários, que é onde uma mutação mediria a prosa:

```
a mesma entrada, nas duas linguagens de sintaxe igual
  ok      Ruby renderiza: 45.000.000,00
  ok      Crystal com Int64 renderiza: 45.000.000,00
  ok      e os dois HTML sao IDENTICOS byte a byte

o mutante: Int64 trocado por Int32, que TEM de falhar
  (trocas no codigo: 6)
  ok      o mutante com Int32 falha em execucao: Arithmetic overflow
```

**O Crystal levanta em vez de dar a volta.** Entre as três respostas possíveis
ao estouro — **promover** (Ruby), **levantar** (Crystal) e **dar a volta** (C) —
a única indefensável é a terceira, e nenhuma das duas linguagens deste par a
escolhe.

### O que o compilador recusa do código Ruby

O `ruby/view.rb` escreve, e funciona:

```ruby
por_categoria[l['categoria']] = (por_categoria[l['categoria']] || 0) + l['centavos']
```

O idioma `|| 0` existe porque no Ruby uma chave ausente devolve `nil`. No
Crystal, `h["ausente"]` **levanta `KeyError`** — medido —, e o `|| 0` nunca
seria alcançado. A tradução correta é `fetch(k, 0_i64)`, que diz o que o código
Ruby **queria** dizer.

É o padrão do porte inteiro: o Crystal não recusa o Ruby por ser diferente, ele
recusa **os lugares onde o Ruby dependia de `nil` como valor de dado**.

### A terceira biblioteca de escape

| via | o apóstrofo |
|---|---|
| `htmlspecialchars` (PHP) | `&#039;` |
| `CGI.escapeHTML` (Ruby) | `&#39;` |
| `HTML.escape` (Crystal) | `&#39;` |

Duas das três concordam com o contrato — **por acidente**. O contrato escolheu
`&#39;` **antes** de medir qualquer biblioteca, e por isso as três
implementações escrevem a função à mão. Os três arquivos têm um modo
`--mostra-divergencia` para a afirmação não envelhecer em silêncio.

## `haxe/` — **uma** fonte, **dois** alvos que este projeto já tem à mão

Este diretório tem `js/view.js` e `php/view.php` como implementações
**independentes**, escritas uma de cada vez, comparadas contra a mesma
referência. O Haxe compila para os dois — e também para Python, C++, Java, C# e
Lua, que este portfólio tem em outros projetos.

Então a pergunta que este arquivo responde não é "o Haxe funciona?". É:

> **"escreva uma vez, rode em qualquer lugar" sobrevive a um `cmp`?**

Para a referência do projeto: **sim**. Os dois alvos dão HTML idêntico a ela e
entre si, na primeira execução.

Fora da referência: **não**, e o ponto exato está medido.

### O achado: o `Int` do Haxe é o inteiro do **alvo**

Eu supus que o limite do alvo JavaScript fosse **2⁵³**, por o `Number` do JS
ser `Float64`. **Errado.** O `Std.int()` do alvo JS compila para `x | 0`, que é
uma operação de **32 bits** — trinta e duas potências antes.

Medido, com um item só no orçamento e **um centavo** de diferença:

| centavos | alvo JS | alvo PHP | |
|---|---|---|---|
| `214748364799` | `2.147.483.647,99` | `2.147.483.647,99` | iguais |
| `214748364800` | **`-2.147.483.648,00`** | `2.147.483.648,00` | **divergem** |

**O alvo JS inverte o sinal do total a partir de uma entrada positiva.** Não é
perda de precisão: é wraparound. Compilação com código 0, execução com código
0, e um orçamento de dois bilhões vira menos dois bilhões.

O limiar exato é **R$ 2.147.483.648,00** — `Int32::MAX × 100` centavos, o ponto
em que `valor / 100` passa do `Int32`.

E isso é precisamente o que o [`crystal/view.cr`](crystal/view.cr) deste mesmo
diretório chama de indefensável. Entre as três respostas ao estouro —
**promover** (Ruby), **levantar** (Crystal), **dar a volta** (C) — o alvo
JavaScript do Haxe faz a terceira, **calado**.

### O compilador pega o **literal** e não pega o **dado**

Ao escrever a medição acima:

```
erro(moeda(214748364800));
View.hx:299: Float should be Int
       ... For function argument 'centavos'
```

**Ele sabe que o número não cabe em `Int`, e diz.** O mesmo valor chegando por
`haxe.Json.parse` como `Dynamic` e atribuído a `Int` passa **sem nenhuma
conferência** — e é esse o caminho que o `main()` usa, porque o dado vem de
fora.

Por isso [`haxe/divergencia.sh`](haxe/divergencia.sh) mede **pelo JSON**: para
exercitar o caminho real, e não o que o compilador consegue ver.

### E o remendo por alvo, para imprimir uma linha

O alvo JavaScript do Haxe **não tem `Sys`**:

```
Accessing this field requires a system platform (php,neko,cpp,etc.)
```

E `-D nodejs` não muda nada: o alvo JS presume **navegador**, onde não existe
saída padrão, argumento de linha de comando nem sistema de arquivos. Então
`Sys.print`, `Sys.args` e `sys.io.File` simplesmente não estão lá.

A consequência são **seis funções com `#if js`** no topo do arquivo, uma para
cada operação de E/S. **Para imprimir uma linha.**

A alternativa idiomática seria a biblioteca `hxnodejs` do `haxelib` — que
exigiria rede e um gerenciador de pacotes a mais no portfólio. O remendo à mão
é mais honesto aqui: deixa a **costura visível** no código, que é o assunto.

### E o alvo PHP exige uma extensão, e não avisa

```
Call to undefined function mb_internal_encoding()
```

O código de inicialização do alvo PHP usa `mbstring`, e o compilador **não diz
isso em lugar nenhum**: a compilação sai com código 0 e o programa morre ao
rodar. Resolvido com `php-mbstring`.

Um compilador que gera código para uma plataforma sabe de quais extensões ele
depende. Não avisar é escolha, não limitação — e a suíte **pula com a causa
nomeada** em vez de falhar com `undefined function`.

### Uma nota sobre compilação que falha e deixa a saída velha

A primeira versão de `View.hx` tinha um `Float should be Int` que **passou
despercebido**, porque o `node saida/haxe.js` continuou respondendo certo —
com o JavaScript gerado **antes** do erro. Uma compilação que falha não apaga
o artefato anterior.

Tanto o `divergencia.sh` quanto a seção da suíte apagam a saída **antes** de
compilar e conferem o código de saída dos **dois** alvos. É a mesma classe de
defeito que um alvo de `make` que o recipe nunca cria, encontrada no
`p09-silicon`.

## Rodando

```bash
sudo apt-get install -y nodejs npm php-cli ruby
sudo /usr/bin/npm install -g \
  typescript@5.9.2 sass@1.93.2 coffeescript@2.7.0 \
  elm@0.19.1-6 purescript@0.15.15 spago@0.21.0

# Dart: livre (BSD), e não tem pacote no Ubuntu
mkdir -p ~/dart && cd ~/dart
B=https://storage.googleapis.com/dart-archive/channels/stable/release/3.14.0/sdk
curl -L -o sdk.zip "$B/dartsdk-linux-x64-release.zip"
curl -L -o sdk.sha256 "$B/dartsdk-linux-x64-release.zip.sha256sum"
sha256sum -c sdk.sha256 && unzip -q sdk.zip

./verifica.sh
```

O nome do arquivo do Dart é `dartsdk-linux-x64-release.zip` — com **hífen**.
A documentação cita largamente `.release.zip`, que devolve `NoSuchKey`. O
caminho certo saiu de listar o *bucket*, e a versão é fixa em `3.14.0` pelo
mesmo argumento do nixpkgs travado no `p12`.

A suíte **pula** o que não está instalado, e `P04_EXIGE=1` transforma todo
"pulado" em falha — que é o que o CI liga.

### Uma armadilha do WSL2 que vale registrar

`command -v npm` nesta máquina resolvia para `/mnt/c/Program Files/nodejs/npm`
— o **npm do Windows** vazando no `PATH` do WSL. As ferramentas instaladas por
ele iam para `AppData/Roaming/npm`, e eram invocadas por tradução de caminho.

O `node`, instalado por `apt`, era o do Linux. **Os dois lados conviviam no
mesmo `PATH`**, e nada acusava.

A correção é instalar `npm` pelo `apt` e usar `/usr/bin/npm` explicitamente
para instalar global. E o cache de `node_modules` fica fora de `/mnt/c` pela
razão medida no `p14-first-code`: lá, os arquivos na DrvFs custaram **1m38s
contra 1,7s** no ext4.

### E o caminho absoluto quebrou no CI, escondido

A suíte chamava `/usr/bin/npm` por caminho absoluto — correto nesta máquina,
e **inexistente no runner do GitHub**, onde o `setup-node` instala em outro
diretório.

Pior: a saída do `npm install` ia para `/dev/null`. Quando ele falhou, o
sintoma que apareceu foi

```
FALHA o TypeScript não compila
error TS2688: Cannot find type definition file for 'node'
```

que manda procurar no TypeScript um defeito que estava na instalação. É o modo
de falha mais recorrente deste portfólio — **o instrumento acusando a peça
errada** — e foi corrigido das duas pontas: o `npm` é escolhido por existência
(`/usr/bin/npm` se houver, senão o do `PATH`), e a falha da instalação agora
aparece com a saída do comando.

## Roadmap

| linguagem | papel | situação |
|---|---|---|
| **JavaScript** | a referência, sem transpilação | ✅ feito |
| **TypeScript** | o front-end principal, e os bugs que o tipo pega | ✅ feito |
| **CoffeeScript** | o arquivo arqueológico | ✅ feito |
| **PHP** | o legado, com *strangler-fig* | ✅ feito |
| **Ruby** | o painel administrativo | ✅ feito |
| **HTML** | o alvo que todos acertam | ✅ feito |
| **CSS** + **Sass** | a folha, com o artefato gerado verificado | ✅ feito |
| **GraphQL** | o contrato dos dados | ✅ feito |
| **Elm** | MVU, *ports*, e o preço da garantia | ✅ feito |
| **PureScript** | classes de tipo, `Effect`, e o FFI que quebrou | ✅ feito |
| **Dart** | a quarta via, com `sound null safety` | ✅ feito |

### O que ainda não existe, e por quê

O plano promete uma tabela comparando **bundle size**, erros em runtime e
velocidade de desenvolvimento entre TS, Elm e PureScript.

As três implementações estão prontas, mas a tabela **não está** — e medir
*bundle size* exige empacotar para o navegador, com minificação e
*tree-shaking* configurados igual nos três. Feito errado, o número compara
configuração de bundler em vez de linguagem.

É exatamente o tipo de medição que o `p03-otp-mesh` deste portfólio aprendeu a
não publicar sem método: **um número sem dispersão ao lado, ou sem o
procedimento descrito, não é medição.** A tabela entra quando o procedimento
estiver escrito.

## Licença

MIT, em `LICENSE`.
