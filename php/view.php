<?php
// view.php — a mesma view, em PHP. O módulo legado da arquitetura.
//
//     php php/view.php dados/orcamento.json
//     php php/view.php --mostra-divergencia
//
// ## Por que PHP está aqui, e não como piada
//
// Porque ele é o legado honesto. O plano deste projeto descreve um módulo PHP
// "sendo estrangulado" — o padrão *strangler-fig*, em que o sistema novo
// cresce em volta do antigo até substituí-lo, sem nunca haver um dia de
// virada.
//
// E para esse padrão funcionar, o módulo antigo e o novo têm de produzir **a
// mesma saída** durante a transição. É exatamente o que este arquivo prova:
// o HTML do PHP é byte a byte igual ao do JavaScript.
//
// PHP 8.5 também não é o PHP de 2005: tem tipos declarados, `match`,
// enums e `strict_types`. Este arquivo usa os três primeiros.
//
// ## O achado deste arquivo: `htmlspecialchars` NÃO serve
//
// O PHP tem escape de HTML na biblioteca padrão, e ele produz um texto
// **diferente** do que as outras linguagens produzem — ver
// `--mostra-divergencia` no fim deste arquivo.
//
//     htmlspecialchars("'", ENT_QUOTES)  ->  &#039;     (zero à esquerda)
//     CGI.escapeHTML("'")  no Ruby       ->  &#39;
//
// Os dois renderizam igual no navegador, e nada avisa. Num projeto que
// compara byte a byte, é divergência — e é por isso que `escapa()` abaixo é
// escrita à mão, com o contrato fixando `&#39;`.

declare(strict_types=1);

// ---------------------------------------------------------------------------
// O escape, caractere por caractere.
//
// `strtr` com um mapa faz UMA passagem e substitui a correspondência mais
// longa primeiro -- o que resolve de graça o problema de ordem que um
// `str_replace` encadeado teria: escapar `<` antes de `&` produziria
// `&amp;lt;`.
// ---------------------------------------------------------------------------

const MAPA_ESCAPE = [
    '&' => '&amp;',
    '<' => '&lt;',
    '>' => '&gt;',
    '"' => '&quot;',
    "'" => '&#39;',
];

function escapa(string $s): string
{
    return strtr($s, MAPA_ESCAPE);
}

// ---------------------------------------------------------------------------
// Dinheiro, de centavos inteiros.
//
// `number_format($c / 100, 2, ',', '.')` faria isto em uma linha, e passaria
// o valor por FLOAT -- o que no p13-legacy-bridge deste portfólio foi medido
// perdendo um centavo. `intdiv` e `%` ficam em inteiro.
// ---------------------------------------------------------------------------

function milhar(int $n): string
{
    $s = (string) $n;
    $fora = '';
    $len = strlen($s);
    for ($i = 0; $i < $len; $i++) {
        if ($i > 0 && ($len - $i) % 3 === 0) {
            $fora .= '.';
        }
        $fora .= $s[$i];
    }
    return $fora;
}

function moeda(int $centavos): string
{
    $negativo = $centavos < 0;
    $abs = abs($centavos);
    $texto = milhar(intdiv($abs, 100)) . ',' . str_pad((string) ($abs % 100), 2, '0', STR_PAD_LEFT);
    return $negativo ? '-' . $texto : $texto;
}

// ---------------------------------------------------------------------------

function renderiza(array $dados): string
{
    $linhas = [];

    $linhas[] = '<table class="orcamento">';
    $linhas[] = '  <caption>' . escapa($dados['titulo']) . '</caption>';
    $linhas[] = '  <thead>';
    $linhas[] = '    <tr><th>item</th><th>categoria</th><th>valor</th></tr>';
    $linhas[] = '  </thead>';
    $linhas[] = '  <tbody>';

    // Array associativo do PHP preserva a ordem de INSERÇÃO, igual ao `Map`
    // do JavaScript. É o que mantém o rodapé na ordem de primeira aparição
    // em vez de alfabética.
    $porCategoria = [];
    $total = 0;

    foreach ($dados['linhas'] as $l) {
        $linhas[] = '    <tr class="' . escapa($l['categoria']) . '">'
            . '<td>' . escapa($l['item']) . '</td>'
            . '<td>' . escapa($l['categoria']) . '</td>'
            . '<td class="valor">' . moeda($l['centavos']) . '</td>'
            . '</tr>';

        $cat = $l['categoria'];
        $porCategoria[$cat] = ($porCategoria[$cat] ?? 0) + $l['centavos'];
        $total += $l['centavos'];
    }

    $linhas[] = '  </tbody>';
    $linhas[] = '  <tfoot>';

    foreach ($porCategoria as $cat => $soma) {
        $linhas[] = '    <tr class="subtotal"><td colspan="2">subtotal '
            . escapa((string) $cat) . '</td><td class="valor">'
            . moeda($soma) . '</td></tr>';
    }

    $linhas[] = '    <tr class="total"><td colspan="2">total</td>'
        . '<td class="valor">' . moeda($total) . '</td></tr>';
    $linhas[] = '  </tfoot>';
    $linhas[] = '</table>';

    return implode("\n", $linhas) . "\n";
}

// ---------------------------------------------------------------------------
// A demonstração da divergência, que é o achado deste arquivo.
//
// Ela existe como modo de execução, e não como comentário, porque uma
// afirmação sobre comportamento de biblioteca que não executa envelhece em
// silêncio. A suíte roda este modo e confere o resultado.
// ---------------------------------------------------------------------------

function mostraDivergencia(): int
{
    $amostra = "'";

    $daBiblioteca = htmlspecialchars($amostra, ENT_QUOTES, 'UTF-8');
    $doContrato = escapa($amostra);

    fwrite(STDERR, "o apostrofo, pelas duas vias:\n");
    fwrite(STDERR, "  htmlspecialchars(ENT_QUOTES) : $daBiblioteca\n");
    fwrite(STDERR, "  escapa() deste arquivo       : $doContrato\n");

    if ($daBiblioteca === $doContrato) {
        fwrite(STDERR, "  CONCORDAM -- o PHP mudou, e o CONTRATO.md precisa ser revisto\n");
        return 1;
    }

    fwrite(STDERR, "  DIVERGEM, como o CONTRATO.md documenta\n");
    return 0;
}

// ---------------------------------------------------------------------------

$args = array_slice($argv, 1);

if (in_array('--mostra-divergencia', $args, true)) {
    exit(mostraDivergencia());
}

$raiz = dirname(__DIR__);
$livres = array_values(array_filter($args, fn($a) => !str_starts_with($a, '--')));
$entrada = $livres[0] ?? $raiz . '/dados/orcamento.json';

if (!file_exists($entrada)) {
    fwrite(STDERR, "nao achei $entrada\n");
    exit(66);
}

$dados = json_decode(file_get_contents($entrada), true, 512, JSON_THROW_ON_ERROR);

if (empty($dados['linhas'])) {
    fwrite(STDERR, "o orcamento nao tem linhas\n");
    exit(65);
}

echo renderiza($dados);
