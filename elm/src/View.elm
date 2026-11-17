port module View exposing (main)

{-| View.elm — a mesma view, em Elm.

    elm make src/View.elm --output=build/elm.js
    node elm/roda.js

# Por que Elm está neste projeto

O plano diz que Elm "prova arquitetura MVU com zero runtime exception". As
duas metades dessa frase merecem precisão, porque a segunda é frequentemente
mal citada.

**A garantia é real e é específica:** um programa Elm que compila não lança
exceção de runtime *vinda do código Elm*. Não há `null`, não há `undefined`,
não há `throw`. O compilador exige que todo `case` cubra todos os construtores
e que todo `Maybe` seja desembrulhado.

**E o limite é igualmente específico:** a garantia para na fronteira. Dados
que entram pelo mundo exterior — *flags*, *ports*, HTTP — chegam como `Value`
e precisam ser **decodificados**. O decodificador pode falhar, e falhar é um
`Result` que o código tem de tratar.

É exatamente o limite que o `ts/view.ts` deste projeto declara sobre o
`as Orcamento`: o tipo protege o código, não a fronteira. A diferença é que
**o Elm obriga a tratar**, e o TypeScript deixa afirmar.

# Por que `Platform.worker` e não `Browser.element`

Este projeto compara saída de texto, não interface. `Platform.worker` é o
programa Elm sem view — ele existe justamente para rodar lógica em Node ou em
*web worker*.

A saída sai por uma **port**: `emite : String -> Cmd msg`. É assim que todo
programa Elm fala com o mundo, e tê-la à vista mostra a arquitetura em vez de
escondê-la atrás de um framework.

-}

import Dict exposing (Dict)
import Json.Decode as D
import Platform


{-| A porta de saída. O `roda.js` ao lado assina e imprime.

`port` só existe em `port module`, e o compilador recusa o módulo se o nome
do arquivo e o do módulo não baterem — um dos muitos lugares em que o Elm
troca flexibilidade por garantia.

-}
port emite : String -> Cmd msg


{-| A porta de erro, separada da de saída.

Ter duas portas em vez de uma com `Result` é decisão de projeto: o lado
JavaScript precisa distinguir sucesso de falha para escolher o código de
saída, e um `Result` codificado em JSON exigiria o JS desembrulhar — ou seja,
mover a lógica para onde não há garantia.

-}
port falha : String -> Cmd msg



-- O DOMÍNIO


type Categoria
    = Fixo
    | Variavel


{-| O tipo, em Elm, é uma UNIÃO FECHADA.

Em TypeScript, `type Categoria = 'fixo' | 'variavel'` é a mesma ideia e vive
só em compilação. Aqui ela vive em execução: não existe `Categoria` que não
seja um destes dois, e todo `case` sobre ela precisa cobrir os dois — ou o
programa não compila.

É a diferença entre tipo como anotação e tipo como construção.

-}
textoCategoria : Categoria -> String
textoCategoria c =
    case c of
        Fixo ->
            "fixo"

        Variavel ->
            "variavel"


type alias Linha =
    { item : String
    , categoria : Categoria
    , centavos : Int
    }


type alias Orcamento =
    { titulo : String
    , linhas : List Linha
    }



-- A DECODIFICAÇÃO: onde a garantia encontra o mundo


categoriaDecoder : D.Decoder Categoria
categoriaDecoder =
    D.string
        |> D.andThen
            (\s ->
                case s of
                    "fixo" ->
                        D.succeed Fixo

                    "variavel" ->
                        D.succeed Variavel

                    outro ->
                        -- Falha EXPLÍCITA, com a mensagem dizendo o valor.
                        --
                        -- Um decodificador que caísse em `Fixo` no caso
                        -- `outro` aceitaria dado inválido em silêncio, e o
                        -- relatório sairia plausível e errado. O Elm não
                        -- obriga a falhar aqui -- obriga a ESCOLHER, e esta é
                        -- a escolha.
                        D.fail ("categoria desconhecida: " ++ outro)
            )


linhaDecoder : D.Decoder Linha
linhaDecoder =
    D.map3 Linha
        (D.field "item" D.string)
        (D.field "categoria" categoriaDecoder)
        (D.field "centavos" D.int)


orcamentoDecoder : D.Decoder Orcamento
orcamentoDecoder =
    D.map2 Orcamento
        (D.field "titulo" D.string)
        (D.field "linhas" (D.list linhaDecoder))



-- ESCAPE E MOEDA, como em todas as outras implementações


escapa : String -> String
escapa s =
    -- `String.foldr` com concatenação à esquerda: uma passagem, e a ordem do
    -- mapa não importa porque cada caractere é decidido isoladamente.
    --
    -- É o mesmo motivo pelo qual as outras implementações usam mapa em vez de
    -- cinco `replace` encadeados: escapar `<` antes de `&` daria `&amp;lt;`.
    String.foldr (\c acc -> escapaChar c ++ acc) "" s


escapaChar : Char -> String
escapaChar c =
    case c of
        '&' ->
            "&amp;"

        '<' ->
            "&lt;"

        '>' ->
            "&gt;"

        '"' ->
            "&quot;"

        '\'' ->
            "&#39;"

        outro ->
            String.fromChar outro


milhar : Int -> String
milhar n =
    let
        s =
            String.fromInt n

        tamanho =
            String.length s
    in
    s
        |> String.toList
        |> List.indexedMap
            (\i c ->
                if i > 0 && modBy 3 (tamanho - i) == 0 then
                    "." ++ String.fromChar c

                else
                    String.fromChar c
            )
        |> String.concat


moeda : Int -> String
moeda centavos =
    let
        negativo =
            centavos < 0

        valor =
            abs centavos

        resto =
            String.padLeft 2 '0' (String.fromInt (modBy 100 valor))

        texto =
            milhar (valor // 100) ++ "," ++ resto
    in
    if negativo then
        "-" ++ texto

    else
        texto



-- A VIEW


{-| Os subtotais, na ordem de PRIMEIRA APARIÇÃO.

Este é o ponto em que o Elm trabalha mais que as outras implementações, e por
uma razão que vale explicar: o `Dict` do Elm é **ordenado por chave**, e não
por inserção. Não existe `Map` com ordem de inserção na biblioteca padrão.

JavaScript, PHP e Ruby ganham isso de graça -- e "de graça" aqui significa
"por uma decisão de implementação que o contrato não deveria depender".

Então a ordem é mantida explicitamente, numa lista de chaves ao lado do
dicionário. É mais código, e é a única forma de o resultado não depender de
como a estrutura foi implementada.

-}
subtotais : List Linha -> List ( Categoria, Int )
subtotais linhas =
    let
        acumula l ( ordem, soma ) =
            let
                chave =
                    textoCategoria l.categoria
            in
            ( if List.member chave ordem then
                ordem

              else
                ordem ++ [ chave ]
            , Dict.update chave
                (\atual -> Just (Maybe.withDefault 0 atual + l.centavos))
                soma
            )

        ( ordemFinal, somas ) =
            List.foldl acumula ( [], Dict.empty ) linhas
    in
    ordemFinal
        |> List.filterMap
            (\chave ->
                Maybe.map2 Tuple.pair
                    (categoriaDeTexto chave)
                    (Dict.get chave somas)
            )


categoriaDeTexto : String -> Maybe Categoria
categoriaDeTexto s =
    case s of
        "fixo" ->
            Just Fixo

        "variavel" ->
            Just Variavel

        _ ->
            Nothing


renderiza : Orcamento -> String
renderiza dados =
    let
        linhaHtml l =
            "    <tr class=\""
                ++ escapa (textoCategoria l.categoria)
                ++ "\"><td>"
                ++ escapa l.item
                ++ "</td><td>"
                ++ escapa (textoCategoria l.categoria)
                ++ "</td><td class=\"valor\">"
                ++ moeda l.centavos
                ++ "</td></tr>"

        subtotalHtml ( cat, soma ) =
            "    <tr class=\"subtotal\"><td colspan=\"2\">subtotal "
                ++ escapa (textoCategoria cat)
                ++ "</td><td class=\"valor\">"
                ++ moeda soma
                ++ "</td></tr>"

        total =
            List.sum (List.map .centavos dados.linhas)
    in
    String.join "\n"
        ([ "<table class=\"orcamento\">"
         , "  <caption>" ++ escapa dados.titulo ++ "</caption>"
         , "  <thead>"
         , "    <tr><th>item</th><th>categoria</th><th>valor</th></tr>"
         , "  </thead>"
         , "  <tbody>"
         ]
            ++ List.map linhaHtml dados.linhas
            ++ [ "  </tbody>", "  <tfoot>" ]
            ++ List.map subtotalHtml (subtotais dados.linhas)
            ++ [ "    <tr class=\"total\"><td colspan=\"2\">total</td><td class=\"valor\""
                    ++ ">"
                    ++ moeda total
                    ++ "</td></tr>"
               , "  </tfoot>"
               , "</table>"
               ]
        )
        ++ "\n"



-- O PROGRAMA


{-| `Platform.worker` com flags.

As flags chegam como `D.Value` -- o tipo do Elm para "JSON que ainda não foi
verificado". Decodificar é obrigatório, e o `Result` do decodificador tem de
ser tratado: o `case` abaixo não compila sem o ramo `Err`.

É a garantia funcionando exatamente onde ela importa.

-}
main : Program D.Value () ()
main =
    Platform.worker
        { init = init
        , update = \_ modelo -> ( modelo, Cmd.none )
        , subscriptions = \_ -> Sub.none
        }


init : D.Value -> ( (), Cmd () )
init flags =
    case D.decodeValue orcamentoDecoder flags of
        Ok dados ->
            if List.isEmpty dados.linhas then
                ( (), falha "o orcamento nao tem linhas" )

            else
                ( (), emite (renderiza dados) )

        Err erro ->
            ( (), falha (D.errorToString erro) )
