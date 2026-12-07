library(tidyverse)
library(patchwork)
library(RMariaDB)
library(DBI)

## Some functions
upper_meaningful_class <- function(str) {
	vec <- str_split(str, " \\| ") |> unlist() |> rev()
	if (!is.na(vec[3])) {
		class <- vec[3]
	} else if (!is.na(vec[2])) {
		class <- vec[2]
	} else {
		class <- vec[1]
	}
	class
}
upper_class <- function(str) {
	vec <- str_split(str, " \\| ") |> unlist() |> rev()
if (!is.na(vec[2])) {
		class <- vec[2]
	} else {
		class <- vec[1]
	}
	class
}

## Connect
mysql_password = 'mysql_26'
con <- dbConnect(
  drv = RMariaDB::MariaDB(),
  dbname = 'chembl_36',
  username = 'root',
  password = mysql_password,
  host = NULL, 
  port = 3306
)

## Input
path_in  <- "C:/.../data/"
path_out <- "C:/.../output/"
data     <- read_tsv(str_glue("{path_in}targets_described_upd.tsv")) |>
											mutate(tid = as.integer(tid)) |>
											select(-inactive_set)
tid_vec  <- data |> pull(tid) |> str_c(collapse = ', ')

## Describe targets further
# Get protein classes for the targets of interest and their components
classification__q <- dbSendQuery(con, str_glue("SELECT td.tid, tc.component_id, cc.protein_class_id, pc.pref_name
													FROM target_dictionary td JOIN
														target_components tc JOIN
														component_class cc JOIN
														protein_classification PC
													WHERE tc.tid = td.tid AND
														cc.component_id = tc.component_id AND
														pc.protein_class_id = cc.protein_class_id"))
target_classes <- dbFetch(classification__q) |> distinct()
dbClearResult(classification__q)
# Get ChEMBL's protein classification, some hits are provided here: https://dev.mysql.com/blog-archive/mysql-8-0-labs-recursive-common-table-expressions-in-mysql-ctes-part-three-hierarchies/
classification__q <- dbSendQuery(con, "SELECT protein_class_id, parent_id, class_level, pref_name
										FROM protein_classification")
all_classes <- dbFetch(classification__q)
dbClearResult(classification__q)
dbDisconnect(con)
# Reconstruct classification for the existing targets
class_list <- all_classes |> column_to_rownames("protein_class_id") |>
					mutate(parent_id = if_else(is.na(parent_id), as.integer(-1), parent_id)) |>
					as.matrix() |>
					t() |>
					as_tibble() |>
					mutate_all(str_trim)
this_class <- target_classes |> pull(protein_class_id) |> sort() |> unique() # 663 of 905 classes are present in the sets
this_classification <- tibble(protein_class_id = rep(NA, length(this_class)), full_classification = rep(NA, length(this_class)))
for (i in seq(1:length(this_class))) {
	classification_vec <- rep(NA, 6)
	k <- 1
	record <- paste0("class_list$", '`', this_class[i] |> eval(), '`') |> str2expression() |> eval()
	classification_vec[k] <- record[3]
	parent <- record[1]
	while (parent != "-1") {
		k <- k + 1
		record <- paste0("class_list$", '`', parent |> eval(), '`') |> str2expression() |> eval()
		classification_vec[k] <- record[3]
		parent <- record[1]
	}
	this_classification[i, 1] <- this_class[i]
	this_classification[i, 2] <- classification_vec |> na.omit() |> str_c(collapse = " | ")
}
data_classes <- data |> select(tid, target_name, target_type, organism, active_set) |>
						inner_join(target_classes, by = "tid") |>
						inner_join(this_classification, by = "protein_class_id") |>
						rowwise() |>
						mutate(full_classification = str_replace(full_classification, "Reader \\| Epigenetic regulator", "Epigenetic regulator, reader")) |>
						mutate(full_classification = str_replace(full_classification, "Writer \\| Epigenetic regulator", "Epigenetic regulator, writer")) |>
						mutate(full_classification = str_replace(full_classification, "Eraser \\| Epigenetic regulator", "Epigenetic regulator, eraser")) |>
						mutate(effective_class     = upper_meaningful_class(full_classification)) |>
						mutate(upper_class         = upper_class(full_classification)) |>
						ungroup()
# Prepare go-data
targets_go <- data |> select(tid, active_set, go_terms) |>
									separate_longer_delim(go_terms, " | ") |>
									distinct()
# Prepare organisms' data
targets_org <- data |> select(tid, active_set, organism) |>
									distinct()
### Summarize
## Targets' classes
classes_sum_propensity <- data_classes |> select(upper_class, effective_class) |>
															group_by(upper_class, effective_class) |>
															summarise(n = n()) |>
															ungroup() |>
															rowwise() |>
															mutate(effective_class = if_else(effective_class == upper_class, str_c(upper_class, "unspecified", sep = ", "), effective_class)) |>
															mutate(effective_class = if_else(effective_class == "Unclassified protein, unspecified", "Unclassified protein", effective_class)) |>
															arrange(desc(n)) |>			
															arrange(effective_class) |>
															arrange(upper_class)
classes_sum_activity  <- data_classes |> filter(active_set == 1) |>
															select(upper_class, effective_class) |>
															group_by(upper_class, effective_class) |>
															summarise(n = n()) |>
															ungroup() |>
															rowwise() |>
															mutate(effective_class = if_else(effective_class == upper_class, str_c(upper_class, "unspecified", sep = ", "), effective_class)) |>
															mutate(effective_class = if_else(effective_class == "Unclassified protein, unspecified", "Unclassified protein", effective_class)) |>
															arrange(desc(n)) |>			
															arrange(effective_class) |>
															arrange(upper_class)
classes_sum <- classes_sum_propensity |> left_join(classes_sum_activity, by = "effective_class") |>
										select(-upper_class.y) |>
										rename(n_prop = n.x, n_act = n.y, upper_class = upper_class.x) |>
										mutate(effective_class = fct_reorder(effective_class, n_prop, .desc = TRUE),
														n_act = replace_na(n_act, 0))
# Plot
classes_sum_plot <- ggplot(classes_sum) +
											geom_bar( stat="identity", aes(x=effective_class, y=n_prop), color="#334996", linewidth=.6, fill="grey90") +
											geom_bar( stat="identity", aes(x=effective_class, y=n_act), color="#801336", linewidth=.6, fill="grey95") +
											scale_y_sqrt(limits = c(0, 2000), breaks = c(10, 50, 100, 150, 200, 300, 400, 500, 600, 700, 800, 1000, 1500, 2000)) +
											labs(x=element_blank(), y="Number of records" ) +
											theme_classic() +
											theme(axis.title.y=element_blank(), axis.text.x=element_text(angle=90, hjust=1, vjust=0.5))
classes_sum_plot
ggsave(str_glue("{path_out}targetClasses_sum.png"), classes_sum_plot, scale = 1.7, width = 7, height = 5, units = "in", dpi = 300)

## Targets' GO-terms
go_sum_propensity <- targets_go |> select(go_terms) |>
												group_by(go_terms) |>
												summarise(n = n()) |>
												arrange(desc(n)) |>			
												arrange(go_terms)
go_sum_activity   <- targets_go |> filter(active_set == 1) |>
												select(go_terms) |>
												group_by(go_terms) |>
												summarise(n = n()) |>
												arrange(desc(n)) |>			
												arrange(go_terms)
go_sum <- go_sum_propensity |> left_join(go_sum_activity, by = "go_terms") |>
										rename(n_prop = n.x, n_act = n.y) |>
										mutate(go_terms = fct_reorder(go_terms, n_prop, .desc = TRUE),
														n_act = replace_na(n_act, 0))
# Plot
go_sum_plot <- ggplot(go_sum) +
											geom_bar( stat="identity", aes(x=go_terms, y=n_prop), color="#334996", linewidth=.6, fill="grey90") +
											geom_bar( stat="identity", aes(x=go_terms, y=n_act), color="#801336", linewidth=.6, fill="grey95") +
											scale_y_sqrt(limits = c(0, 5200), breaks = c(10, 50, 100, 150, 200, 300, 400, 500, 600, 700, 800, 1000, 1500, 2000, 3000, 5000)) +
											labs(x=element_blank(), y="Number of records" ) +
											theme_classic() +
											theme(axis.title.y=element_blank(), axis.text.x=element_text(angle=90, hjust=1, vjust=0.5))
go_sum_plot
ggsave(str_glue("{path_out}targetGOterms_sum.png"), go_sum_plot, scale = 1.7, width = 7, height = 5, units = "in", dpi = 300)

## Targets' organisms
org_sum_propensity <- targets_org |> select(organism) |>
												group_by(organism) |>
												summarise(n = n()) |>
												arrange(organism)  |>
												arrange(desc(n))   |>
												slice_head(n = 30)
org_sum_activity   <- targets_org |> filter(active_set == 1) |>
												select(organism) |>
												group_by(organism) |>
												summarise(n = n()) |>
												arrange(organism)  |>
												arrange(desc(n))
org_sum <- org_sum_propensity |> left_join(org_sum_activity, by = "organism") |>
												rename(n_prop = n.x, n_act = n.y) |>
												mutate(organism = fct_reorder(organism, n_prop, .desc = TRUE),
														n_act = replace_na(n_act, 0))
# Plot
org_sum_plot <- ggplot(org_sum) +
											geom_bar( stat="identity", aes(x=organism, y=n_prop), color="#334996", linewidth=.6, fill="grey90") +
											geom_bar( stat="identity", aes(x=organism, y=n_act), color="#801336", linewidth=.6, fill="grey95") +
											scale_y_sqrt(limits = c(0, 5200), breaks = c(10, 50, 100, 150, 200, 300, 400, 500, 600, 700, 800, 1000, 1500, 2000, 3000, 5000)) +
											labs(x=element_blank(), y="Number of records" ) +
											theme_classic() +
											theme(axis.title.y=element_blank(), axis.text.x=element_text(angle=90, hjust=1, vjust=0.5))
org_sum_plot
ggsave(str_glue("{path_out}targetOrganisms_sum.png"), org_sum_plot, scale = 1.7, width = 7, height = 5, units = "in", dpi = 300)
