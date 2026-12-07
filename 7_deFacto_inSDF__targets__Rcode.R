library(tidyverse)
library(RMariaDB)
library(DBI)

# Connect
mysql_password = '20_mysql_24'
con <- dbConnect(
  drv = RMariaDB::MariaDB(),
  dbname = 'chembl_36',
  username = 'root',
  password = mysql_password,
  host = NULL, 
  port = 3306
)

## Suitable GO-terms' IDs
gos <- "'GO:0009636', 'GO:0006914', 'GO:0009058', 'GO:0005975', 'GO:0009056', 'GO:0007155', 'GO:0007049', 'GO:0008219', 'GO:0030154', 'GO:0051301', 'GO:0008283', 'GO:0006520', 'GO:0022607', 'GO:0051276', 'GO:0019835', 'GO:0007010', 'GO:0003677', 'GO:0017144', 'GO:0030198', 'GO:0006091', 'GO:0040007', 'GO:0042592', 'GO:0008289', 'GO:0006629', 'GO:0040011', 'GO:0065003', 'GO:0061024', 'GO:0008152', 'GO:0032259', 'GO:0007005', 'GO:0006913', 'GO:0016310', 'GO:0043473', 'GO:0043065', 'GO:0005515', 'GO:0006461', 'GO:0006457', 'GO:0016485', 'GO:0006508', 'GO:0006950', 'GO:0044281', 'GO:0006412', 'GO:0055085', 'GO:0006810', 'GO:0016192', 'GO:0006805'"
## Import the data
path        <- "C:/.../data/"
act_prop    <- read_file(str_glue("{path}molT_potentiallyTOX_propensity_set.SDF"))  |>
										as_tibble() |>
										separate_longer_delim(value, delim = "\r\n\r\n$$$$") |>
										separate_wider_delim(value, delim = "\r\n>  <compound_id>\r\n", names = c("molfile", "compound_id"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(compound_id, delim = "\r\n>  <chembl_ids>\r\n", names = c("compound_id", "chembl_ids"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(chembl_ids,  delim = "\r\n>  <activity>\r\n", names = c("chembl_ids", "tid"), too_many = "merge", too_few = "align_start") |>
										select(-molfile) |>
										mutate_all(str_trim) |>
										separate_longer_delim(tid, delim = "\r\n") |>
										mutate(propensity_set = 1,
											     tid = str_replace(tid, "target_", "")) |>
										filter(!is.na(compound_id))
act_act     <- read_file(str_glue("{path}molT_potentiallyTOX_interaction_set.SDF")) |> as_tibble() |>
										separate_longer_delim(value, delim = "\r\n\r\n$$$$") |>
										separate_longer_delim(value, delim = "\r\n\r\n$$$$") |>
										separate_wider_delim(value, delim = "\r\n>  <compound_id>\r\n", names = c("molfile", "compound_id"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(compound_id, delim = "\r\n>  <chembl_ids>\r\n", names = c("compound_id", "chembl_ids"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(chembl_ids,  delim = "\r\n>  <activity>\r\n", names = c("chembl_ids", "tid"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(tid,  delim = "\r\n>  <activity_value>\r\n", names = c("tid", "activity_value"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(activity_value,  delim = "\r\n>  <cutoffs>\r\n", names = c("activity_value", "cutoff"), too_many = "merge", too_few = "align_start") |>
										select(-molfile) |>
										mutate_all(str_trim) |>
										separate_longer_delim(c(tid, activity_value, cutoff), delim = "\r\n") |>
										mutate(active_set = 1,
											     tid = str_replace(tid, "target_", "")) |>
										mutate(is_active = if_else(str_starts(tid, "!"), 0, 1)) |>
										mutate(tid = str_replace(tid, "!", "")) |>
										filter(!is.na(compound_id))
act_act_inact     <- read_file(str_glue("{path}molT_potentiallyTOX_interaction_act&inact_set.SDF")) |> as_tibble() |>
										separate_longer_delim(value, delim = "\r\n\r\n$$$$") |>
										separate_longer_delim(value, delim = "\r\n\r\n$$$$") |>
										separate_wider_delim(value, delim = "\r\n>  <compound_id>\r\n", names = c("molfile", "compound_id"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(compound_id, delim = "\r\n>  <chembl_ids>\r\n", names = c("compound_id", "chembl_ids"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(chembl_ids,  delim = "\r\n>  <activity>\r\n", names = c("chembl_ids", "tid"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(tid,  delim = "\r\n>  <activity_value>\r\n", names = c("tid", "activity_value"), too_many = "merge", too_few = "align_start") |>
										separate_wider_delim(activity_value,  delim = "\r\n>  <cutoffs>\r\n", names = c("activity_value", "cutoff"), too_many = "merge", too_few = "align_start") |>
										select(-molfile) |>
										mutate_all(str_trim) |>
										separate_longer_delim(c(tid, activity_value, cutoff), delim = "\r\n") |>
										mutate(inactive_set = 1,
											     tid = str_replace(tid, "target_", "")) |>
										mutate(is_active = if_else(str_starts(tid, "!"), 0, 1)) |>
										mutate(tid = str_replace(tid, "!", "")) |>
										filter(!is.na(compound_id) & is_active == 0)						

## Export activity and testing records
write_tsv(act_prop, str_glue("{path}propensity_records.tsv"))
write_tsv(act_act, str_glue("{path}active_records.tsv"))
write_tsv(act_act_inact, str_glue("{path}inactive_records.tsv"))

## Prepare the information on targets
prop_targets   <- act_prop       |> select(tid, propensity_set) |> distinct()
act_targets    <- act_act        |> select(tid, active_set) |> distinct()
inact_targets  <- act_act_inact  |> select(tid, inactive_set) |> distinct()
targets <- left_join(prop_targets, act_targets, by = "tid") |>
						left_join(inact_targets, by = "tid") |>
						mutate(active_set = if_else(is.na(active_set), 0, 1),
							 	inactive_set = if_else(is.na(inactive_set), 0, inactive_set),
								tid = as.integer(tid))
tids <- targets |> pull(tid) |> unique() |> str_c(collapse = ', ')
target__query <- dbSendQuery(con, str_glue("SELECT td.tid, td.chembl_id, td.pref_name as target_name, td.target_type, td.organism,
												tc.component_id, cg.go_id as go_ids,
												gc.pref_name as go_terms
											FROM target_dictionary td JOIN
												target_components tc  JOIN
												component_go cg       JOIN
												go_classification as gc
											WHERE td.tid IN ({tids}) AND
												cg.go_id IN ({gos})  AND
												td.tid = tc.tid      AND
												tc.component_id = cg.component_id AND
												cg.go_id = gc.go_id"))
target__result <- dbFetch(target__query) |> select(-component_id)
dbClearResult(target__query)
dbDisconnect(con)
# Many actions here are needed just to check things
target_info    <- target__result |> distinct() |>
						group_by(tid) |>
						mutate(go_ids = str_c(go_ids |> sort() |> unique(), collapse = " | "), go_terms = str_c(go_terms |> sort() |> unique(), collapse = " | "),
							   chembl_id = str_c(chembl_id |> sort() |> unique(), collapse = ", "),
							   target_name = str_c(target_name |> sort() |> unique(), collapse = ", "),
							   target_type = str_c(target_type |> sort() |> unique(), collapse = ", "),
							   organism = str_c(organism |> sort() |> unique(), collapse = ", ")) |>
						ungroup() |>
						distinct()
targets_described <- targets |> left_join(target_info, by = "tid")

## Export the results
write_tsv(targets_described, str_glue("{path}targets_described_upd.tsv"), quote = "all")