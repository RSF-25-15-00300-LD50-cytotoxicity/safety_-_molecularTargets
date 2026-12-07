library(tidyverse)

## Import the data
path        <- "C:/.../data/"
act_prop    <- read_file(str_glue("{path}molT_potentiallyTOX_propensity_set.SDF"))  |>
										as_tibble() |>
										separate_longer_delim(value, delim = "\r\n\r\n$$$$") |>
										separate_wider_delim(value, delim = "\r\n>  <compound_id>\r\n", names = c("molfile", "compound_id"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(compound_id, delim = "\r\n>  <chembl_ids>\r\n", names = c("compound_id", "chembl_ids"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(chembl_ids,  delim = "\r\n>  <activity>\r\n", names = c("chembl_ids", "tid"), too_many = "merge", too_few = "align_start") |>
										filter(!is.na(compound_id))
act_act     <- read_file(str_glue("{path}molT_potentiallyTOX_interaction_set.SDF")) |> as_tibble() |>
										separate_longer_delim(value, delim = "\r\n\r\n$$$$") |>
										separate_longer_delim(value, delim = "\r\n\r\n$$$$") |>
										separate_wider_delim(value, delim = "\r\n>  <compound_id>\r\n", names = c("molfile", "compound_id"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(compound_id, delim = "\r\n>  <chembl_ids>\r\n", names = c("compound_id", "chembl_ids"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(chembl_ids,  delim = "\r\n>  <activity>\r\n", names = c("chembl_ids", "tid"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(tid,  delim = "\r\n>  <activity_value>\r\n", names = c("tid", "activity_value"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(activity_value,  delim = "\r\n>  <cutoffs>\r\n", names = c("activity_value", "cutoff"), too_many = "merge", too_few = "align_start") |>
										filter(!is.na(compound_id))

## Sample
set.seed(89)
prop_sample <- act_prop |> slice_sample(n = 6000)
act_sample  <- act_act  |> slice_sample(n = 6000)

## Export the data
prop_sample_2w <- prop_sample |> mutate(f_1 = "\r\n>  <compound_id>\r\n", f_3 = "\r\n\r\n>  <tid>\r\n",
										f_4 = "\r\n\r\n>  <chembl_ids>\r\n", end_rec = "\r\n\r\n$$$$",
										compound_id = str_trim(compound_id),
										chembl_ids = str_trim(chembl_ids),
										tid = str_trim(tid)) |>
								 select(molfile, f_1, compound_id, f_3, tid, f_4, chembl_ids, end_rec) |>
								 unite(rec, molfile:end_rec, sep = "")
act_sample_2w <- act_sample |> mutate(f_1 = "\r\n>  <compound_id>\r\n", f_3 = "\r\n\r\n>  <tid>\r\n",
										f_4 = "\r\n\r\n>  <chembl_ids>\r\n", end_rec = "\r\n\r\n$$$$",
										compound_id = str_trim(compound_id),
										chembl_ids = str_trim(chembl_ids),
										tid = str_trim(tid)) |>
								 select(molfile, f_1, compound_id, f_3, tid, f_4, chembl_ids, end_rec) |>
								 unite(rec, molfile:end_rec, sep = "")

## Export
write_lines(prop_sample_2w[[1]] |> str_replace("\r\n", ""), str_glue("{path}propensity_sample__6000.SDF"), sep = "\r\n")
write_lines(act_sample_2w[[1]]  |> str_replace("\r\n", ""), str_glue("{path}active_sample__6000.SDF"), sep = "\r\n")