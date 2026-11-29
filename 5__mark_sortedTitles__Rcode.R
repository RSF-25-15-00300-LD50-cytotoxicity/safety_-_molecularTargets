library(tidyverse)

## Input
path      <- "C:/.../data/"
# Read titles
titles   <- read_tsv(str_glue("{path}title_s_n.tsv"))
# Read additional terms
terms     <- read_tsv(str_glue("{path}empyrical_labels.tsv")) |>
				group_by(label) |>
				mutate(length = n()) |>
				mutate(text = text |> str_to_lower() |> unique() |> sort() |> str_c(collapse = "|")) |>
				ungroup() |>
				distinct()
# Get names
names_rslt <- c(names(titles), terms[,2] |> pull())
## Process
# Check for matches in titles
for (i in seq(1:nrow(titles))) {
	for (k in seq(1:nrow(terms))) {
		n_matches        <- str_count(titles[i,1] |> pull(), terms[k,1] |> pull())
		fraq_matches     <- n_matches / terms[k,3] |> pull()
		titles[i, 3 + k]  <- fraq_matches 
	}
}
# Add names
names(titles) <- names_rslt
titles <- titles |> arrange(n)

## Export the results
write_tsv(titles, str_glue("{path}titles_sorted-labeled.tsv"))