library(dplyr)
library(tidyr)
library(ggplot2)
library(quantreg)
library(modelsummary)

# Constants for easy reference
US_GEOFIPS <- "00000"
TOTAL_PCE_LINECODE <- 1 

pce_level_df <- read.csv("data/raw/pce_level.csv", skip=3)
state_gdp_df <- read.csv("data/raw/state_gdp.csv", skip=3)

# Creating csv's for percentage change from previous period
get_per_diff_df <- function (original_df, start_year, end_year) {
  prev_year <- start_year
  new_df <- original_df
  for (x in (start_year + 1):end_year) {
    prev_str <- paste("X", prev_year, sep="")
    cur_str <- paste("X", x, sep="")
    new_col_str <- as.character(x)
    new_df <- mutate(new_df, "{new_col_str}":=((.data[[cur_str]] / .data[[prev_str]])-1)*100)
    prev_year <- prev_year + 1
  }
  return(new_df |> select(-starts_with("X")))
}
per_diff_df <- get_per_diff_df(pce_level_df, 2010, 2025)
View(per_diff_df)
write.csv(per_diff_df, file = "data/processed/pce_percentage_diff.csv")



# Creating CSVs for regression variables

LINE_CODES = c(4, 5, 6) # GDP, Income, Disposible Income

# Population data from census
pre_2020_pop_df <- read.csv("~/Downloads/apportionment.csv")
post_2020_pop_df <- read.csv("~/Downloads/NST-EST2025-ALLDATA.csv")
filtered_post_2020 <- post_2020_pop_df |> 
  select(SUMLEV,REGION,DIVISION,STATE,NAME,ESTIMATESBASE2020,starts_with("POPESTIMATE")) |> 
  filter(SUMLEV==40,NAME!="Puerto Rico", NAME != "District of Columbia") |> 
  pivot_longer(cols=starts_with("POPESTIMATE"), names_to = "year", values_to = "est_population") |>
  mutate(year=as.integer(sub("^POPESTIMATE", "", year)))
filtered_pre_2020 <- pre_2020_pop_df |> 
  select("Name","Geography.Type","Year","Resident.Population") |>
  filter(.data[["Geography.Type"]]=="State", Year > 2000 & Year < 2020, Name!="Puerto Rico" & Name != "District of Columbia") |> 
  rename(population=Resident.Population) |>
  mutate(population=as.integer(gsub( ",", "", population))) |> 
  rowwise() |> 
  mutate(year = list(seq(Year, Year + 9))) |>
  unnest(year) 
state_pop_df <- full_join(filtered_post_2020, filtered_pre_2020, by=join_by(year, est_population==population, NAME==Name)) |>
  select(NAME, year, est_population) |> 
  rename(name=NAME)
write.csv(state_pop_df, file = "data/processed/state_population.csv")


transform_str_na <- function(value) {
  if (typeof(value) == "integer") {
    return(value)
  } else if (value == "(NA)") {
    return(NA)
  }
  return(as.integer(value))
}

# Pulling state GDP data from BEA
filtered_state_gdp_df <- state_gdp_df |> filter(LineCode %in% LINE_CODES, GeoFIPS!="00000") |> 
  mutate(X2025=sapply(X2025, transform_str_na)) |>
  pivot_longer(cols=starts_with("X20"), names_to = "year", values_to="value") |> 
  pivot_wider(names_from = Description, values_from = value) |>
  group_by(year, GeoFIPS, GeoName)|> 
  summarise(gdp=first(.data[["  Gross domestic product (GDP)"]], na_rm=TRUE), personal_income=first(.data[["  Personal income"]], na_rm=TRUE), disposible_income=first(.data[["  Disposable personal income"]], na_rm=TRUE), .groups = "drop_last") |> 
  mutate(year=as.integer(sub("X", "", year)))

national_pce_df <- per_diff_df |> filter(GeoFIPS == US_GEOFIPS, LineCode==TOTAL_PCE_LINECODE) |> 
  pivot_longer(cols=starts_with("20"), names_to = "year", values_to = "us_pce") |> select(year, us_pce)
state_pce_df <- per_diff_df |> filter(!(GeoFIPS %in% c("00000","11000","91000", "92000", "93000", "94000", "95000", "96000", "97000", "98000")), LineCode==TOTAL_PCE_LINECODE) |> 
  pivot_longer(cols=starts_with("20"), names_to = "year", values_to = "pce_pecentage")
combined_df <-left_join(state_pce_df, national_pce_df, by="year") 

regression_df <- left_join(combined_df |> mutate(year=as.integer(year)), filtered_state_gdp_df, by=join_by(GeoFIPS, GeoName, year))
regression_df <- left_join(regression_df, state_pop_df, by=join_by(GeoName==name, year))
regression_df <- mutate(regression_df, diff_pce=pce_pecentage - us_pce)
write.csv(regression_df, file = "data/processed/state_pce_census_data.csv")

