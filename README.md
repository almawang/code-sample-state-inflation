# code-sample-state-inflation

R based analysis of state levels of inflation This repo contains a proof of concept analysis replicating analysis from a paper on inflation.

## Usage

To rerun using new data(see [R notebook](PCEPerState.Rmd) for data sources), add the files to `data/raw` and update the file names in `create_cleaned_inflation_data.R` Then run

```{bash}
Rscript create_cleaned_inflation_data.R
```

A knit readable version of the report is available at [`PCE_PerState.pdf`](PCE_PerState.pdf).
