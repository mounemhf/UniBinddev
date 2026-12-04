# UniBind Enrichment

This package runs UniBind `oneSetBg` enrichment from the command line. It asks which reference transcription factor binding site (TFBS) datasets overlap a query region set more often than expected relative to a background.

UniBind provides TFBS datasets derived from public ChIP-seq experiments. LOLA compares these datasets with the query and background using region overlaps and Fisher exact tests. The result is an enrichment association, not proof of TF binding or regulation in the user's cells.

For background information, see the [UniBind publication](https://doi.org/10.1186/s12864-021-07760-6) and the [UniBind enrichment documentation](https://unibind.uio.no/enrichment/).

## Requirements

- macOS ARM64 or Linux AMD64
- [Pixi](https://pixi.sh)
- Internet access for dependency installation and the initial database download
- Query and background BED files selected by the user

The example workflow has been tested on macOS ARM64 and Linux AMD64.

## Installation and database setup

Install the exact package versions recorded in `pixi.lock`:

```bash
pixi install --locked
```

Download or verify a reference database by explicitly selecting the species, assembly, and collection. For example:

```bash
pixi run unibind-setup \
  --species human \
  --assembly hg38 \
  --collection robust
```

`pixi install` prepares the software environment. `unibind-setup` prepares the reference data. These steps are separate so the database can be checked or updated before analysis.

`unibind-enrich` never downloads reference data. If the selected database is missing, it stops with a message suggesting the appropriate `unibind-setup` command. This makes downloads explicit and allows analysis with previously prepared data.

For the human hg38 robust example, the database is `data/hg38_robust_UniBind_LOLA.RDS` from Zenodo record `4161027`. It is approximately 0.8 GB. Later runs reuse the local file when its size and MD5 checksum match the Zenodo metadata.

Use `pixi run unibind-setup --list` to list TFBS databases already downloaded in the data directory.

### Available databases

Zenodo record `4161027` contains 34 RDS files: 17 TFBS databases and 17 universe files. For `oneSetBg`, only the selected TFBS database is needed.

| Species key | Assembly | Robust database | Permissive database |
|---|---|---|---|
| `human` | `hg38` | `hg38_robust_UniBind_LOLA.RDS` | `hg38_permissive_UniBind_LOLA.RDS` |
| `mouse` | `mm10` | `mm10_robust_UniBind_LOLA.RDS` | `mm10_permissive_UniBind_LOLA.RDS` |
| `rat` | `Rnor_6.0` | `Rnor_6.0_robust_UniBind_LOLA.RDS` | `Rnor_6.0_permissive_UniBind_LOLA.RDS` |
| `zebrafish` | `GRCz11` | `GRCz11_robust_UniBind_LOLA.RDS` | `GRCz11_permissive_UniBind_LOLA.RDS` |
| `drosophila` | `dm6` | `dm6_robust_UniBind_LOLA.RDS` | `dm6_permissive_UniBind_LOLA.RDS` |
| `celegans` | `WBcel235` | `WBcel235_robust_UniBind_LOLA.RDS` | `WBcel235_permissive_UniBind_LOLA.RDS` |
| `arabidopsis` | `TAIR10` | `TAIR10_robust_UniBind_LOLA.RDS` | `TAIR10_permissive_UniBind_LOLA.RDS` |
| `scerevisiae` | `R64-1-1` | `R64-1-1_robust_UniBind_LOLA.RDS` | `R64-1-1_permissive_UniBind_LOLA.RDS` |
| `spombe` | `ASM294v2` | Not available | `ASM294v2_permissive_UniBind_LOLA.RDS` |

By default, databases are stored in the `data/` directory. Use `--output-dir` to choose a different local directory for downloaded databases.

## Input

Provide two BED files:

1. Query regions: the regions to interpret.
2. Background regions: the regions that were tested or could have been selected in the experiment.

Both files must use the same assembly as the selected database. Every query region should overlap a background region. A background that represents the measured or tested regions is recommended.

Before starting R, the command checks that both files exist, are readable, contain regions, and have valid start and end coordinates. Query and background paths must be provided explicitly.

## Run an analysis

Run the included Fleischer example:

```bash
pixi run unibind-enrich oneSetBg \
  --database unibind \
  --species human \
  --assembly hg38 \
  --collection robust \
  data/example_Fleischer_et_al/clusterA_200bp_hg38.bed \
  data/example_Fleischer_et_al/450k_probes_hg38_200bp.bed \
  results/unibind_robust
```

The arguments after the options are the query BED, background BED, and output directory. Database, species, assembly, and collection are required. For your own analysis, replace the two example paths with `query.bed` and `background.bed`.

For the Fleischer example, the analysis tests 4,166 reference datasets. FOXA1, GATA3, ESR1, GATA2 and AR appear among the leading TF collections. This agrees with the published breast-cancer example, but enrichment remains a statistical association.

## Output

The output directory contains:

| File | Meaning |
|---|---|
| `allEnrichments.tsv` | Complete enrichment table with statistics and reference metadata |
| `col_<TF>.tsv` | Results separated by TF collection |
| `lolaLocResults.RDS` | Enrichment results as an R object |
| `cell_summary` | Unique cell-type values in the result table |
| `allEnrichments_swarm.pdf` and `allEnrichments_swarm.pdf.png` | Swarm plot of all reference datasets, coloured by the top 10 TF collections, `Other` and `N.S.` |
| `allEnrichments_interactive_swarm.html` | Interactive swarm plot with the same point positions and metadata in point tooltips |
| `all_enrichment_beeswarmplot.png` and `.pdf` | Static beeswarm figures for the top TF collections |
| `Unibind_enrichment_ranking.png` | Static ranking figure |
| `all_enrichment_interactive_beeswarmplot.html` | Interactive beeswarm with metadata in point tooltips |
| `Unibind_enrichment_interactive_ranking.html` | Interactive ranking with TF and metadata in point tooltips |
| `success` or `failed` | Workflow status marker |

Important columns in `allEnrichments.tsv` include:

| Column | Meaning |
|---|---|
| `collection` | TF or collection name |
| `support` | Number of query regions overlapping the reference dataset |
| `pValueLog` | Negative log10-transformed Fisher p-value |
| `oddsRatio` | Enrichment effect estimate |
| `b`, `c`, `d` | Other cells of the Fisher contingency table |
| `rnkPV`, `rnkOR`, `rnkSup` | Ranks by p-value, odds ratio and support |
| `cellType`, `tissue`, `treatment` | Biological context of the reference experiment |
| `dataSource`, `filename` | Reference provenance |

Open the interactive HTML files in a browser and hover over points to inspect individual reference datasets. Exact values should be taken from `allEnrichments.tsv` because plot labels are rounded.

Interactive HTML uses `plotly::partial_bundle` to keep each plot in one self-contained file while including only necessary Plotly components. This reduces HTML size without changing enrichment results or interactive tooltips.

The swarm plot reproduces the original `swarm_plot.py` seaborn figure in R: one swarm of all datasets with `userSet == 1`, coloured by the first 10 significant TF collections in table order, `Other` and `N.S.` (`pValueLog < 2`), using the Paired palette. Points are placed with an R port of seaborn's swarm algorithm on a fixed 4.96 x 3.696 inch panel, the default Matplotlib axes size, because swarm placement depends on the physical marker and panel size. As in seaborn, points that do not fit in the swarm width are drawn on its edges. For the Fleischer example, the R positions are identical to seaborn 0.13.2's swarm algorithm when ties are broken in table order; the original Python figure breaks ties with NumPy's unstable default sort, so individual points can sit at mirrored or neighbouring positions.

PNG previews use R's optimized `ragg` encoder at 300 dpi. The dense point layer in the swarm PDF is rasterized at 300 dpi while axes and labels remain vector-based. The beeswarm PDF stays fully vector-based because rasterization made it larger. These settings reduce file size without lowering resolution or changing enrichment results.

## Validation example

The Fleischer example was used to validate the workflow on macOS ARM64 and Linux AMD64. It produced 4,166 dataset rows with zero mismatches for support, p-values, and odds ratios when compared with the webtool-validated result. Static and interactive plots were also generated. Additional species and operating systems should be validated separately.

### Example enrichment results

These are the first three rows in the validated `allEnrichments.tsv` output:

| Dataset | Cell type | Collection | Support | pValueLog | Odds ratio |
|---|---|---|---:|---:|---:|
| dbSet 1647 | NA | FOXA1 | 587 | 288.894961605688 | 8.88522808541762 |
| dbSet 1681 | MCF7 | FOXA1 | 415 | 273.033248397142 | 13.1224955673179 |
| dbSet 1642 | MCF7 | FOXA1 | 405 | 270.424886929208 | 13.4216446267903 |

`support` is the number of query regions overlapping the reference TFBS dataset. `pValueLog` is the negative log10-transformed Fisher p-value, so a higher value means a smaller p-value. `oddsRatio` describes the strength of the enrichment. The cell type and other metadata identify the reference experiment.

### Presenting the plots

| Output | What to show |
|---|---|
| `allEnrichments_swarm.pdf.png` | All reference datasets in one swarm, coloured by collection. The y-axis shows `-log10(p-value)`; datasets with `pValueLog < 2` are shown as `N.S.`. |
| `all_enrichment_beeswarmplot.png` | The leading TF collections, with one point per reference experiment. Higher points have smaller p-values. |
| `Unibind_enrichment_ranking.png` | P-value rank on the x-axis and significance on the y-axis, useful for comparing leading results with weaker associations. |
| `allEnrichments_interactive_swarm.html` | Hover over swarm points to see the real collection behind `Other` and `N.S.`, significance, odds ratio, support, cell type, treatment and `dbSet`. Click legend entries to hide or show collections, and zoom in to separate the stacked points on the swarm edges. |
| `all_enrichment_interactive_beeswarmplot.html` | Hover over points to inspect TF, significance, cell type, and treatment. |
| `Unibind_enrichment_interactive_ranking.html` | Inspect ranked datasets and their metadata interactively. |

Start with `allEnrichments.tsv` for exact values, then use the swarm plot to compare TF collections and the ranking plot to show the full distribution. Open the HTML files in a browser to inspect individual reference experiments.

### Swarm plot

![UniBind swarm plot](img/allEnrichments_swarm.pdf.png)

### Ranking plot

![UniBind enrichment ranking plot](img/Unibind_enrichment_ranking.png)

### Project structure and generated files

```text
unibind_raw_project/
├── README.md
├── .gitignore
├── pixi.toml
├── pixi.lock
├── bin/
│   ├── UniBind_run.sh
│   ├── UniBind_setup.sh
│   ├── UniBind_enrich.sh
│   ├── UniBind_enrichment_swarmplot.R
│   ├── lola.R
│   └── zenodo_fetch.py
├── img/
│   ├── allEnrichments_swarm.pdf.png
│   ├── Unibind_enrichment_beeswarmplot.png
│   └── Unibind_enrichment_ranking.png
├── .pixi/                         # dependency environment created by Pixi
├── data/                          # downloaded database and bundled example inputs
│   ├── example_Fleischer_et_al/
│   │   ├── clusterA_200bp_hg38.bed
│   │   └── 450k_probes_hg38_200bp.bed
│   └── hg38_robust_UniBind_LOLA.RDS
└── results/                       # outputs created by unibind-enrich
    └── unibind_robust/
        ├── allEnrichments.tsv
        ├── lolaLocResults.RDS
        ├── cell_summary
        ├── allEnrichments_swarm.pdf
        ├── allEnrichments_swarm.pdf.png
        ├── allEnrichments_interactive_swarm.html
        ├── all_enrichment_beeswarmplot.png
        ├── all_enrichment_beeswarmplot.pdf
        ├── all_enrichment_interactive_beeswarmplot.html
        ├── Unibind_enrichment_ranking.png
        ├── Unibind_enrichment_interactive_ranking.html
        ├── col_<TF>.tsv
        └── success
```

The `bin/` directory contains the executable workflow scripts. `img/` contains the example figures. `data/` contains the bundled example BED files and the database downloaded by `unibind-setup`. `.pixi/` and `results/` are generated when the tool is installed and run, and are not included in the repository. `allEnrichments.tsv` contains the complete enrichment table, while `col_<TF>.tsv` files contain results separated by TF collection. The `success` file is an empty marker written after successful completion.

### Reference dataset

Fleischer T, Tekpli X, Mathelier A, et al. **DNA methylation at enhancers identifies distinct breast cancer lineages.** *Nature Communications* 8, 1379 (2017).

DOI: [10.1038/s41467-017-00510-x](https://doi.org/10.1038/s41467-017-00510-x)
