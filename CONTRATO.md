# O contrato: a mesma view, byte a byte, em N linguagens

Este projeto reimplementa a **mesma view** — uma tabela de orçamento com
totais — em várias linguagens, e a prova de equivalência é `cmp` sobre o HTML
gerado.

A tese não é "sei N linguagens de web". É que **o navegador não liga para a
linguagem**, e por isso a comparação só é honesta se as saídas forem
idênticas. Qualquer diferença é ou um defeito, ou uma decisão que o contrato
não fixou.

## O que o contrato fixa, e por que cada item

### 1. Dinheiro é inteiro de centavos, formatado por regra explícita

Os dados guardam `centavos: 123456`, e a view imprime `1.234,56`.

Nenhuma implementação usa a formatação de moeda da sua biblioteca padrão.
`Intl.NumberFormat` em JS, `number_format` em PHP e `'%.2f' %` em Ruby dão
resultados **diferentes** para o mesmo número — separador de milhar, posição
do símbolo, e arredondamento.

E o motivo de fundo é o mesmo do `p13-legacy-bridge`: dinheiro em ponto
flutuante perde centavo. Aqui o valor **nunca** é `float`:

```
centavos = 123456
inteiro  = centavos / 100   (divisão inteira)  -> 1234
resto    = centavos % 100                      -> 56
texto    = milhar(inteiro) + "," + dois_digitos(resto)
```

A função `milhar` insere `.` a cada três dígitos, da direita para a esquerda,
e está escrita à mão em todas as implementações. É mais código e é o que
torna a comparação possível.

### 2. O escape de HTML é especificado caractere por caractere

**Este é o item que separa as implementações.** Cada linguagem tem uma função
de escape, e elas **não concordam**:

| caractere | o que o contrato exige | `htmlspecialchars` (PHP) | `CGI.escapeHTML` (Ruby) |
|---|---|---|---|
| `&` | `&amp;` | `&amp;` | `&amp;` |
| `<` | `&lt;` | `&lt;` | `&lt;` |
| `>` | `&gt;` | `&gt;` | `&gt;` |
| `"` | `&quot;` | `&quot;` | `&quot;` |
| `'` | `&#39;` | `&#039;` **(três dígitos)** | `&#39;` |

A linha do apóstrofo é o achado: o PHP escreve `&#039;` com zero à esquerda, e
o Ruby escreve `&#39;`. **São dois textos diferentes para a mesma entidade**, e
o navegador renderiza os dois igual — então nada avisa.

Num projeto que compara byte a byte, isso é uma divergência. O contrato fixa
`&#39;`, e cada implementação escreve a função de escape **à mão** em vez de
chamar a da biblioteca.

> Trocar uma função de biblioteca por cinco substituições escritas à mão é o
> tipo de decisão que parece retrocesso e é o oposto: a biblioteca resolve
> "escapar", e o contrato precisa de "escapar **assim**".

### 3. Os dados têm caracteres que forçam o escape

`dados/orcamento.json` inclui, de propósito, uma linha chamada

```
Café <orgânico> & "especial" 'barato'
```

Ela exercita os cinco caracteres de uma vez, mais acento UTF-8. Uma suíte que
só usasse nomes simples passaria sem testar escape nenhum.

### 4. Nada de espaço em branco acidental

* uma linha por elemento, com indentação de dois espaços;
* terminador `\n`, nunca `\r\n` — fixado explicitamente em cada
  implementação, porque o padrão em Windows é o outro;
* nenhum espaço no fim de linha;
* o arquivo termina com uma quebra de linha.

Cada um desses já quebrou a comparação de algum projeto deste portfólio.

### 5. A ordem é a do arquivo, e os totais são calculados

A view não ordena nada: a ordem das linhas é a do JSON. Ordenar introduziria
a questão de **qual** ordenação, e `sort` de texto difere entre linguagens
por causa de *collation* — `Café` antes ou depois de `Cafe` depende da locale.

Os totais, sim, são calculados: soma por categoria e total geral, em centavos
inteiros.

## A saída esperada

`dados/esperado/view.html`, gerado pela implementação de referência em
JavaScript e conferido pelas outras:

```html
<table class="orcamento">
  <thead>
    <tr><th>item</th><th>categoria</th><th>valor</th></tr>
  </thead>
  ...
```

## O papel de cada linguagem

| linguagem | papel no produto | o que ela prova aqui |
|---|---|---|
| **JavaScript** | a referência | o mínimo, sem transpilação |
| **TypeScript** | o front-end principal | tipos no mesmo código, e o que eles pegam |
| **CoffeeScript** | o arquivo **arqueológico** | por que ela morreu, e o que ficou dela |
| **PHP** | o módulo legado | `strangler-fig`: o novo convive com o antigo |
| **Ruby** | o painel administrativo | onde Rails ainda entrega mais rápido |
| **HTML** | a saída | o alvo que todos têm de acertar |
| **CSS** + **Sass** | a folha de estilo | o Sass compila para o CSS de referência, byte a byte |
| **GraphQL** | o contrato dos dados | o esquema que tipa o que a view consome |

As três vias de front-end que o plano pede — **Elm**, **PureScript** e
**Dart** — entram depois, e a tabela de comparação de *bundle size* e erros de
runtime que o plano promete depende delas.
