-- | Main.purs — a mesma view, em PureScript.
-- |
-- |     spago run
-- |
-- | # Por que PureScript, ao lado do Elm
-- |
-- | O plano diz que PureScript "mostra Haskell no browser", e a comparação
-- | com o Elm é o que torna as duas linguagens interessantes **juntas**:
-- | elas resolvem o mesmo problema — tipos fortes no front-end — com
-- | filosofias opostas sobre o que é aceitável abrir mão.
-- |
-- | | | Elm | PureScript |
-- | |---|---|---|
-- | | efeitos | só por `Cmd`/`port`, declarados no tipo do programa | `Effect a`, em qualquer função |
-- | | classes de tipo | **não existem** | sim, como em Haskell |
-- | | ordem superior | limitada de propósito | completa |
-- | | interop com JS | só por `port`, com decodificação obrigatória | `foreign import`, direto |
-- | | garantia | "nenhuma exceção vinda de código Elm" | depende de quem escreve o `foreign` |
-- |
-- | A consequência prática aparece neste diretório: **o Elm precisou de um
-- | `roda.js`** — um harness em JavaScript para ler arquivo e escrever na
-- | saída — e o PureScript não precisa de nenhum. Ele tem `Effect`, e lê o
-- | arquivo sozinho.
-- |
-- | Isso é vantagem do PureScript? Para este projeto, sim. Para a garantia do
-- | Elm, é exatamente o preço dela: o Elm não pode fazer efeito arbitrário
-- | **porque** o compilador quer poder afirmar que não há exceção.
-- |
-- | As duas posições são defensáveis, e tê-las lado a lado, resolvendo o
-- | mesmo problema, é mais informativo que qualquer tabela de comparação.

module Main where

import Prelude

import Data.Array (concat, elem, filter, foldl, length, null, snoc)
import Data.Either (Either(..))
import Data.Foldable (sum)
import Data.Maybe (Maybe(..))
import Data.String (joinWith)
import Data.String.CodeUnits (singleton, toCharArray)
import Effect (Effect)
import Effect.Class.Console (error)

-- O DOMÍNIO
--
-- `data Categoria` é uma união fechada, como em Elm. A diferença: aqui ela
-- ganha instâncias de classe de tipo, e `show` vem de graça depois de
-- `derive`.

data Categoria = Fixo | Variavel

derive instance eqCategoria :: Eq Categoria

textoCategoria :: Categoria -> String
textoCategoria Fixo = "fixo"
textoCategoria Variavel = "variavel"

categoriaDeTexto :: String -> Maybe Categoria
categoriaDeTexto "fixo" = Just Fixo
categoriaDeTexto "variavel" = Just Variavel
categoriaDeTexto _ = Nothing

type Linha =
  { item :: String
  , categoria :: Categoria
  , centavos :: Int
  }

type Orcamento =
  { titulo :: String
  , linhas :: Array Linha
  }

-- ESCAPE E MOEDA
--
-- Idênticos em comportamento às outras implementações, e escritos à mão pelo
-- mesmo motivo: a biblioteca resolve "escapar", e o contrato precisa de
-- "escapar assim".

escapaChar :: Char -> String
escapaChar '&' = "&amp;"
escapaChar '<' = "&lt;"
escapaChar '>' = "&gt;"
escapaChar '"' = "&quot;"
escapaChar '\'' = "&#39;"
escapaChar c = singleton c

escapa :: String -> String
escapa s = joinWith "" (map escapaChar (toCharArray s))

-- `milhar` com índice: o `foldl` carrega a posição, porque PureScript não
-- tem `indexedMap` no Prelude e trazer `Data.Array.mapWithIndex` seria mais
-- uma importação para três linhas.
milhar :: Int -> String
milhar n =
  let
    s = show n
    cs = toCharArray s
    tamanho = length cs
    passo acc c =
      { i: acc.i + 1
      , fora:
          acc.fora
            <> (if acc.i > 0 && mod (tamanho - acc.i) 3 == 0 then "." else "")
            <> singleton c
      }
  in
    (foldl passo { i: 0, fora: "" } cs).fora

doisDigitos :: Int -> String
doisDigitos n = if n < 10 then "0" <> show n else show n

moeda :: Int -> String
moeda centavos =
  let
    negativo = centavos < 0
    valor = if negativo then -centavos else centavos
    texto = milhar (valor / 100) <> "," <> doisDigitos (mod valor 100)
  in
    if negativo then "-" <> texto else texto

-- OS SUBTOTAIS, na ordem de primeira aparição.
--
-- O mesmo trabalho extra que o Elm precisou fazer, e pela mesma razão: não há
-- mapa com ordem de inserção na biblioteca padrão, e depender da ordem de um
-- `Map` seria depender de uma decisão de implementação.

subtotais :: Array Linha -> Array { categoria :: Categoria, soma :: Int }
subtotais linhas =
  let
    categorias =
      foldl
        ( \acc l ->
            if elem (textoCategoria l.categoria) (map textoCategoria acc) then acc
            else snoc acc l.categoria
        )
        []
        linhas

    somaDe cat =
      sum (map _.centavos (filter (\l -> l.categoria == cat) linhas))
  in
    map (\cat -> { categoria: cat, soma: somaDe cat }) categorias

-- A VIEW

renderiza :: Orcamento -> String
renderiza dados =
  let
    linhaHtml l =
      "    <tr class=\"" <> escapa (textoCategoria l.categoria)
        <> "\"><td>"
        <> escapa l.item
        <> "</td><td>"
        <> escapa (textoCategoria l.categoria)
        <> "</td><td class=\"valor\">"
        <> moeda l.centavos
        <> "</td></tr>"

    subtotalHtml s =
      "    <tr class=\"subtotal\"><td colspan=\"2\">subtotal "
        <> escapa (textoCategoria s.categoria)
        <> "</td><td class=\"valor\">"
        <> moeda s.soma
        <> "</td></tr>"

    total = sum (map _.centavos dados.linhas)

    partes = concat
      [ [ "<table class=\"orcamento\">"
        , "  <caption>" <> escapa dados.titulo <> "</caption>"
        , "  <thead>"
        , "    <tr><th>item</th><th>categoria</th><th>valor</th></tr>"
        , "  </thead>"
        , "  <tbody>"
        ]
      , map linhaHtml dados.linhas
      , [ "  </tbody>", "  <tfoot>" ]
      , map subtotalHtml (subtotais dados.linhas)
      , [ "    <tr class=\"total\"><td colspan=\"2\">total</td><td class=\"valor\">"
            <> moeda total
            <> "</td></tr>"
        , "  </tfoot>"
        , "</table>"
        ]
      ]
  in
    joinWith "\n" partes <> "\n"

-- A FRONTEIRA COM O MUNDO
--
-- `foreign import` é o interop direto do PureScript com JavaScript, e é onde
-- a garantia termina — exatamente como o `port` do Elm e o `as` do
-- TypeScript.
--
-- A diferença: aqui a assinatura que eu escrevo é a que o compilador acredita.
-- Se `leArquivo` devolvesse `null`, o tipo `String` estaria mentindo e nada
-- avisaria. No Elm, o decodificador obriga a tratar.
--
-- Essa é a troca que o PureScript faz, e tê-la declarada é melhor que
-- descobri-la.

foreign import leArquivo :: String -> Effect String
foreign import caminhoPadrao :: Effect String

-- | Escreve em stdout SEM acrescentar quebra de linha.
-- |
-- | `Effect.Class.Console.log` acrescenta uma, e `renderiza` ja termina com
-- | uma -- a saida teria DUAS no fim, e o `cmp` acusaria um byte de
-- | diferenca. O tipo de divergencia que nao e de logica e quebra a
-- | comparacao do mesmo jeito.
-- |
-- | A primeira versao deste arquivo resolvia isso cortando o ultimo
-- | caractere em PureScript, com umas quinze linhas de manipulacao de array.
-- | Funcionava e era ilegivel. Uma funcao estrangeira de uma linha faz o
-- | certo: nao acrescentar nada que nao foi pedido.
foreign import escreve :: String -> Effect Unit

-- | A decodificacao, com TODOS os construtores passados para dentro.
-- |
-- | `Left`, `Right`, `Fixo` e `Variavel` sao argumentos porque **nao da para
-- | fabricar construtor do PureScript em JavaScript**.
-- |
-- | A primeira versao deste FFI criava `{ tag: 'Fixo' }` do lado JS, que e
-- | como varias linguagens representam uniao. O PureScript nao: ele compila
-- | construtor nulario para um singleton proprio, e o resultado foi
-- |
-- |     Error: Failed pattern match at Main (line 55...): Object
-- |
-- | em tempo de EXECUCAO -- o compilador nao tinha como saber, porque a
-- | assinatura do `foreign import` e uma promessa que ele acredita.
-- |
-- | E essa e a licao do FFI, aqui e em qualquer linguagem: a fronteira nao e
-- | verificada, entao ela tem de ser ESTREITA. Passar os construtores em vez
-- | de imita-los e o que a mantem assim.
foreign import decodificaOrcamento
  :: String
  -> (String -> Either String Orcamento)
  -> (Orcamento -> Either String Orcamento)
  -> Categoria
  -> Categoria
  -> Effect (Either String Orcamento)

main :: Effect Unit
main = do
  caminho <- caminhoPadrao
  conteudo <- leArquivo caminho
  resultado <- decodificaOrcamento conteudo Left Right Fixo Variavel
  case resultado of
    Left erro -> error erro
    Right dados ->
      if null dados.linhas then error "o orcamento nao tem linhas"
      else escreve (renderiza dados)
