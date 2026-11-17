# webstack — a mesma view, byte a byte, em N linguagens

Uma tabela de orçamento renderizada por **JavaScript, TypeScript,
CoffeeScript, PHP e Ruby** — com o HTML comparado por `cmp` — mais a folha de
estilo em **Sass/CSS** e o contrato de dados em **GraphQL**.

> **Status:** 9 das 12 linguagens previstas, com **21 verificações**.
> JavaScript, TypeScript, CoffeeScript, PHP, Ruby, HTML, CSS, Sass e GraphQL
> estão completos. Faltam Elm, PureScript e Dart — as três vias de front-end
> que a tabela comparativa do plano exige. Ver [Roadmap](#roadmap).

## A tese

**O navegador não liga para a linguagem.** Cinco implementações produzem o
mesmo HTML, byte a byte, e qualquer diferença é ou um defeito, ou uma decisão
que o contrato não fixou.

```
  ok    PHP: idêntico à referência, byte a byte
  ok    Ruby: idêntico à referência, byte a byte
  ok    TypeScript: idêntico à referência, byte a byte
  ok    CoffeeScript: idêntico à referência, byte a byte
```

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

## Os dados forçam o escape

`dados/orcamento.json` inclui, de propósito, uma linha chamada

```
Café <orgânico> & "especial" 'barato'
```

Ela exercita os cinco caracteres de uma vez, mais acento UTF-8. Uma suíte que
só usasse nomes simples passaria sem testar escape nenhum.

## Rodando

```bash
sudo apt-get install -y nodejs npm php-cli ruby
sudo npm install -g typescript@5.9.2 sass@1.93.2 coffeescript@2.7.0
./verifica.sh
```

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
| **Elm** | arquitetura MVU, e **zero exceção em runtime** | a fazer |
| **PureScript** | Haskell no navegador | a fazer |
| **Dart** | a quarta via, com Flutter Web | a fazer |

As três que faltam são as que o **entregável do plano** exige: a tabela
comparando *bundle size*, erros em runtime e velocidade de desenvolvimento
entre TS, Elm e PureScript. Sem elas, a tabela não existe — e prometê-la antes
seria o oposto do que este portfólio faz.

## Licença

MIT, em `LICENSE`.
