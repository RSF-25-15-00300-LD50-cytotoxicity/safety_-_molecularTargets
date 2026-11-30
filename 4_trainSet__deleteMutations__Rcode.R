library(tidyverse)

### Import the data
path      <- "C:/.../data/"
targets 	<- read_tsv(str_glue("{path}/targets.tsv"), guess_max = 900000)
assays 		<- read_tsv(str_glue("{path}/assays.tsv"), guess_max = 900000)

### Process
## filter out assays, which targets are somehow not in targets table
assays <- assays |> semi_join(targets)

## Delete records on mutated targets, they are more of interest while searching novel actives, not for safety assessment
assays <- assays |> filter(is.na(variant_id))


### Export the results
write_tsv(assays, str_glue("{path}assays_ok.tsv"))