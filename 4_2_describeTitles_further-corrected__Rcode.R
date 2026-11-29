library(tidyverse)
library(SnowballC)
library(rgl)
library(plotly)
library(lacunr)
library(wakefield)
library(reticulate)
library(umap)

### Sort of experimental approach, technical aspects are not quite sturdy
### is OK, since the manual screening is planned
## Some functions
describe_phrase__l <- function(phrase) {
	phrase <- str_to_lower(phrase) |> str_replace_all("[^aA-zZ\\s]", "") |> str_replace_all("\\s", "_")
	p_vec  <- str_split(phrase, "") |> unlist()
	d_vec <- rep(NA, length(p_vec))
	for (i in seq(1:length(p_vec))) {
		lft  <- p_vec[i-1]
		cntr <- p_vec[i]
		rght <- p_vec[i+1]
		if (is_empty(lft)) {lft = ""}
		if (is.na(rght)) {rght = ""}
		d_vec[i] <- str_c( "d__d__", str_c( lft, cntr, rght, collapse = ""), collapse = "")
	}
	d_str <- d_vec |> unique() |> sort() |> str_c(collapse = "\t")
	d_str
}
describe_phrase__w <- function(phrase) {
	phrase <- str_to_lower(phrase) |> str_replace_all("[^aA-zZ\\s]", "")
	p_vec  <- str_split(phrase, "[\\s-]") |> map(wordStem) |> unlist()
	d_vec <- rep(NA, length(p_vec))
	for (i in seq(1:length(p_vec))) {
		first  <- p_vec[i-1]
		second <- p_vec[i]
		pair   <- c(first, second) |> sort()
		if (is_empty(first)) {first = ""}
		if (is.na(second)) {second = ""}
		d_vec[i] <- str_c("d__d__", str_c( pair, collapse = ""), collapse = "")
	}
	d_str <- d_vec |> unique() |> sort() |> str_c(collapse = "\t")
	d_str
}

## Input
path       <- "C:/.../data/"
path_2_env <- "C:/.../umap_env"
# Read titles
titles    <- read_tsv(str_glue("{path}titles_described.tsv")) |> filter(!is.na(d__safety))

## Describe further
#  Get descriptors
titles_d_d__ <- titles |> select(title, d__safety) |>
							   rowwise() |>
						       mutate(l_tripple = describe_phrase__l(title),
							         w_tripple = describe_phrase__w(title)) |>
						       mutate(d__lw = c(str_split(l_tripple, "\t") |> unlist(), str_split(w_tripple, "\t") |> unlist()) |> unique() |> sort() |> str_c(collapse = "\t")) |>
						       ungroup() |>
						       select(-l_tripple, -w_tripple) |>
						       separate_longer_delim(d__lw, delim = "\t")

# Cut tails: delete descriptors which occur too often and rare descriptors
delete_dsc <- titles_d_d__ |> select(d__lw) |> group_by(d__lw) |>
						summarise(n=n()) |>
						arrange(desc(n)) |>
						filter(n > 10000 | n < 50)
titles_d_d_ <- titles_d_d__ |> distinct() |> anti_join(delete_dsc, by = "d__lw")

# Transform to wide form
titles_s  <- titles_d_d_ |> pivot_wider(names_from = d__lw, values_from = d__lw) |>
								mutate_at(vars(starts_with("d__d__")), ~if_else(is.na(.), 0, 1)) |>
								mutate_at(vars(starts_with("d__d__")), as.integer) |>
								group_by(across(starts_with("d__d__"))) |>
								mutate(title = str_c(title, collapse = " | "), d__safety = str_c(d__safety, collapse = " | ")) |>
								slice_head(n = 1) |>
								ungroup()

# Export, just in case (computationally expensive)
write_tsv(titles_s, str_glue("{path}titles_describedFurther.tsv"))
# Read if needed
#titles_s <- read_tsv(str_glue("{path}titles_describedFurther.tsv"))

## Reduce the dimensionality, two-stage procedure to emphasize the role of ontology mappings
# Reducing structural features of the titles
# Reduce
# NB, somehow UMAP-parocedure takes too long to be finished
# Probably, it is not a method's objective limitation, maybe some bug
# Anyway, the idea is to use probably UMAP variant (umap-learn 0.5.11) for Python and instructions for UMAPing large dataset from
# https://umap-learn.readthedocs.io/en/latest/large_datasets.html
# Python main UMAP version has a lot of additional features,
# which will be used minimally, since the basic setup is what interesting (and enough) at this time.
# It is said that numpy arrays will be needed to manipulate arrays for UMAP in Python,
# Thus first I created dedicated umap environment with umap-learn and numpy as follows:
# python -m venv C:\...\umap_env
# C:\...\umap_env\Scripts\activate
# pip install umap-learn
# pip install numpy
# then the data for transfering from R to Python should be prepared
# I have a titles_s, which is a tibble containing titles (character) and many columns of descriptors' values (integer)
# Idea is to convert firtst column (character) to row names and convert the whole thing to matrix, which is 2D array in R
# And should be parceable by Python's numpy just fine
titles_s_m <- titles_s |> select(-title, -d__safety) |> as.matrix()
# How to use Python from R is well described in https://rstudio.github.io/reticulate/
# And UMAP instructions are from https://umap-learn.readthedocs.io/en/latest/basic_usage.html
# Best of two worlds, basically
use_virtualenv(path_2_env)
numpyr        <- import("numpy")
umapr         <- import("umap")
# By default numpy preserves order of elements
numpyr_titles <- numpyr$asarray(titles_s_m)
umap_reducer_xyz  <- umapr$UMAP(n_neighbors = as.integer(20), n_components = as.integer(3), metric = 'manhattan', compatibility_layout = TRUE, random_state = as.integer(83))
umap_reducer_xy  <- umapr$UMAP(n_neighbors = as.integer(20), n_components = as.integer(2), metric = 'manhattan', compatibility_layout = TRUE, random_state = as.integer(83))
umap_reducer_n  <- umapr$UMAP(n_neighbors = as.integer(20), n_components = as.integer(1), metric = 'manhattan', compatibility_layout = TRUE, random_state = as.integer(83))
start_t   <- Sys.time()
s_umap_xyz    <- umap_reducer_xyz$fit_transform(numpyr_titles) |> as_tibble(name_repair = "minimal")
end_t     <- Sys.time()
umap_time_xyz <- end_t - start_t
start_t   <- Sys.time()
s_umap_n    <- umap_reducer_n$fit_transform(numpyr_titles) |> as_tibble(name_repair = "minimal")
end_t     <- Sys.time()
umap_time_n <- end_t - start_t
# Fast as expected
titles_s_xyz <- titles_s |> select(title, d__safety) |> bind_cols(s_umap_xyz)  |>
					rename(X = `V1`, Y = `V2`, Z = `V3`) |>
 					separate_longer_delim(c(title, d__safety), delim = " | ")
titles_s_n   <- titles_s |> select(title, d__safety) |> bind_cols(s_umap_n)  |>
					rename(n = `V1`) |>
 					separate_longer_delim(c(title, d__safety), delim = " | ")
# Export, just in case (computationally expensive)
write_tsv(titles_s_xyz, str_glue("{path}title_s_xyz.tsv"))
write_tsv(titles_s_n, str_glue("{path}title_s_n.tsv"))
# Read if needed
#titles_s_xyz <- read_tsv(str_glue("{path}title_s_xyz.tsv"))
# Visualize
plot_ly(x = titles_s_xyz$X, y = titles_s_xyz$Y, z = titles_s_xyz$Z,
			type = "scatter3d", color = titles_s_n$n, size = .5, alpha = .25)
# Binarize the resulting UMAP coordinates via voxelization
titles_s_voxels <- voxelize( titles_s_xyz |> as.data.frame() |> select(-title),
							c(1.5, 1.5, 1.5), threads = 10 ) |>
					as_tibble() |> 
					# assign IDs to voxels
					mutate(id = str_c("d__u__", row_number())) |>
					mutate(xmin = (X - .75) |> round(2), xmax = (X + .75) |> round(2),
						   ymin = (Y - .75) |> round(2), ymax = (Y + .75) |> round(2),
						   zmin = (Z - .75) |> round(2), zmax = (Z + .75) |> round(2))
# Assign actual points to voxels, not efficient
titles_s_xyz$voxel   = rep(NA, nrow(titles_s_xyz))
titles_s_xyz$voxel_n = rep(NA, nrow(titles_s_xyz))
for (i in seq(1:nrow(titles_s_xyz))) {
	for (k in seq(1:nrow(titles_s_voxels))) {
		if( titles_s_voxels[k,6]  |> pull() < titles_s_xyz[i,3] |> pull() &
		    titles_s_voxels[k,7]  |> pull() >= titles_s_xyz[i,3] |> pull() &
		    titles_s_voxels[k,8]  |> pull() < titles_s_xyz[i,4] |> pull() &
		    titles_s_voxels[k,9]  |> pull() >= titles_s_xyz[i,4] |> pull() &
		    titles_s_voxels[k,10] |> pull() < titles_s_xyz[i,5] |> pull() &
		    titles_s_voxels[k,11] |> pull() >= titles_s_xyz[i,5] |> pull()  ) {
			titles_s_xyz[i,6] <- titles_s_voxels[k,5] |> pull()
			titles_s_xyz[i,7] <- titles_s_voxels[k,4] |> pull()
			break
		}
	}
}
# Check if a point not in any voxel exists
titles_s_xyz_na <- titles_s_xyz |> filter(is.na(voxel))
if (nrow(titles_s_xyz_na) > 0) {
	for (i in seq(1:nrow(titles_s_xyz_na))) {
		# Find the nearest voxel (using center) and assign it to NA record
		distances_from_centers <- rep(NA, nrow(titles_s_voxels))
		for (k in seq(1:nrow(titles_s_voxels))) {
			distances_from_centers[k] <- sqrt( (pull(titles_s_voxels[k,1]) - pull(titles_s_xyz_na[i,3]))^2 + (pull(titles_s_voxels[k,2]) - pull(titles_s_xyz_na[i,4]))^2 + (pull(titles_s_voxels[k,3]) - pull(titles_s_xyz_na[i,5]))^2 )
		}
		titles_s_xyz_na[i,6] <- titles_s_voxels[which.min(distances_from_centers), 5] |> pull()
		titles_s_xyz_na[i,7] <- titles_s_voxels[which.min(distances_from_centers), 4] |> pull()
	}
	titles_s_xyz    <- titles_s_xyz |> filter(!is.na(voxel))
	titles_s_xyz    <- bind_rows(titles_s_xyz, titles_s_xyz_na)
}
# Binarize belonging to voxels
titles_s_bin <- titles_s_xyz |> select(-voxel_n) |> pivot_wider(names_from = voxel, values_from = voxel) |>
						mutate_at(vars(starts_with("d__u__")), ~if_else(is.na(.), 0, 1)) |>
						mutate_at(vars(starts_with("d__u__")), as.integer)

## Reduce again using manual labels, ontologies and binarized UMAP results
# Prepare the data, this piece is not reproducible and not intended at the moment
titles_lou <- titles |> inner_join(titles_s_bin, by = "title") |>
							select(-X, -Y, -Z) |>
							unite("binkey", 2:96, remove = FALSE) |>
							bind_cols(titles |> select(title)) |>
							rename(title = `title...1`) |>
							select(-`title...98`) |>
							group_by(binkey) |>
							mutate(title = str_c(title, collapse = " | ")) |>
							ungroup() |>
							distinct() |>
							mutate(category = "actual") |>
							select(title, binkey, category, starts_with("d__")) |>
							mutate_at(vars(starts_with("d__")), as.integer) |>
							rename(d__safety = d__safety.x)

## UMAP, using umap-learn from Python, since fast and main variant
numpyr_titles_lou <- numpyr$asarray((titles_lou) |> select(-title, -binkey, -category) |> as.matrix())
lou_umap_xy   <- umap_reducer_xy$fit_transform(numpyr_titles_lou) |> as_tibble(name_repair = "minimal")
lou_umap_n    <- umap_reducer_n$fit_transform(numpyr_titles_lou) |> as_tibble(name_repair = "minimal")
title_lou_n   <- lou_umap_n |> bind_cols(titles_lou |> select(title, category, d__safety)) |>
					rename(n = V1) |>
					arrange(n) |>
 					separate_longer_delim(title, delim = " | ") |>
 					filter(category != "sample")
title_lou_xy <- lou_umap_xy |> bind_cols(titles_lou |> select(title, category, d__safety)) |>
					rename(x = V1, y = V2) |>
 					separate_longer_delim(title, delim = " | ") |>
 					filter(category != "sample")


# #red OVERALL, manual scan of the titles sorted using only umaped structural descriptors seems to be more convinient
# direct integration of ontologies into descriptions of titles is tempting, but requeres more thorough work, while proposed approach is rather simplistic. 

## Export the results
write_tsv(title_lou_n,  str_glue("{path}titles_lou_n.tsv"))
write_tsv(title_lou_xy, str_glue("{path}titles_lou_xy.tsv"))