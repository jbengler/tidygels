# Ladders

The catalogue of ladders (molecular weight and DNA size markers) that
[`mark_ladder()`](https://jbengler.github.io/tidygels/reference/mark_ladder.md)
and
[`gel_gadget()`](https://jbengler.github.io/tidygels/reference/gel_gadget.md)
know. Use the name in `ladder`. Ladders that are not in the catalogue
can always be used by giving the sizes directly.

## Usage

``` r
gel_ladders()
```

## Value

A tibble with one row per ladder: `name`, `vendor`, `catalog` (catalogue
number), `type` (`"protein"` or `"DNA"`), `unit`, `gel` (gel system the
sizes refer to) and `sizes` (a list column, from the largest band to the
smallest).

## Details

Sizes are the apparent sizes given by the manufacturers for the standard
gel system named in `gel`. Ladders run differently in other systems (for
example Bis-Tris gels with MES or MOPS buffer), and manufacturers
publish separate charts for them. Check the chart for your gel system
and the lot you use: ladders get reformulated.

## Examples

``` r
gel_ladders()
#> # A tibble: 7 × 7
#>   name                           vendor          catalog type  unit  gel   sizes
#>   <chr>                          <chr>           <chr>   <chr> <chr> <chr> <lis>
#> 1 PageRuler Plus Prestained      Thermo Fisher   26619   prot… kDa   Tris… <dbl>
#> 2 PageRuler Prestained           Thermo Fisher   26616   prot… kDa   Tris… <dbl>
#> 3 Spectra Multicolor Broad Range Thermo Fisher   26634   prot… kDa   Tris… <dbl>
#> 4 Precision Plus Protein         Bio-Rad         161037… prot… kDa   Tris… <dbl>
#> 5 GeneRuler 1 kb                 Thermo Fisher   SM0311  DNA   bp    agar… <dbl>
#> 6 GeneRuler 100 bp Plus          Thermo Fisher   SM0321  DNA   bp    agar… <dbl>
#> 7 NEB 1 kb                       New England Bi… N3232   DNA   bp    agar… <dbl>
```
