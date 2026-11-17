{-
Welcome to a Spago project!
You can edit this file as you like.

Need help? See the following resources:
- Spago documentation: https://github.com/purescript/spago
- Dhall language tour: https://docs.dhall-lang.org/tutorials/Language-Tour.html

When creating a new Spago project, you can use
`spago init --no-comments` or `spago init -C`
to generate this file without the comments in this block.
-}
{ name = "my-project"
, dependencies =
  -- As dependencias sao DECLARADAS, e nao descobertas: o spago so expoe ao
  -- compilador o que esta nesta lista, e a primeira versao deste arquivo
  -- tinha so `console`, `effect` e `prelude`. O erro foi
  -- `Module Data.String.CodeUnits was not found`, seis vezes -- uma por
  -- modulo faltando.
  --
  -- E isso e um acerto do spago, nao um atrito: a lista e o manifesto do que
  -- o projeto usa, e um `import` que nao esta nela nao compila.
  [ "arrays"
  , "console"
  , "effect"
  , "either"
  , "foldable-traversable"
  , "maybe"
  , "prelude"
  , "strings"
  ]
, packages = ./packages.dhall
, sources = [ "src/**/*.purs", "test/**/*.purs" ]
}
