library(tidyverse)

# Only interactions with high probability to be direct will be considered: BAO_0000357 according to BAO

### Import the data
path        <- "C:/.../data/"
targets 	<- read_tsv(str_glue("{path}targets.tsv"), guess_max = 900000) |> mutate(tid = as.character(tid))
assays 		<- read_tsv(str_glue("{path}assays.tsv"), guess_max = 900000) |> mutate(tid = as.character(tid))
### Subset targets and assays
# initial targets subsetting
targets_d <- targets
# initial assays subsetting
assays_d  <- assays    |> filter(bao_format == "BAO_0000357")
targets_d <- targets_d |> semi_join(assays_d)
assays_d  <- assays_d  |> semi_join(targets_d)

# Export the results
write_tsv(targets_d, str_glue("{path}targets_d.tsv"))
write_tsv(assays_d, str_glue("{path}assays_d.tsv"))