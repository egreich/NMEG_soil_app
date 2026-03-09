### Workflow for processing hydrometer data

# Set working directory
setwd("~/Documents/Emma/NAU/NMfluxtowers/NMEG_soil_analysis/Hydrometer/20220216") # set directory

# Import the packages you'll need
library(tidyverse)

# Read in the csv file
dataIN = read.csv("Hydrometerdata.csv")


### Processing data sheet

# Grab the rows and columns you want (there may be too many blank rows at the end when importing a csv file)
dataIN2 = dataIN[1:134,-c(2:24, 32)] # df[rows,columns]

# Rename columns
dataIN2 <- dataIN2 %>% # piping
  rename(sample = 1, fsand = 2, fclay = 3, fsilt = 4, fcoarse = 5, Drainage.Rate = 8)

# Make numeric columns the correct class
dataIN2[,c(2:8)] <- lapply(dataIN2[,c(2:8)],as.numeric)

# Make depth, site, and hole number columns
df <- dataIN2 %>% mutate(site = substr(sample,1L,6L),
                         hole = substr(sample,8L,8L),
                         depth = substr(sample,10L,14L)) # extract first character

df2 <- df[, c(1, 9, 10, 11, 2, 3, 4, 5, 6, 7, 8)] # Reorder columns; This is the final df for data that's separated by hole #

# Create avg dataframe

df2_avg <- df2[,-3] %>%
  group_by(site, depth) %>%
  summarise(fsand_mean = mean(fsand), fsand_sd = sd(fsand, na.rm = T), 
            fclay_mean = mean(fclay), fclay_sd = sd(fclay, na.rm = T), 
            fsilt_mean = mean(fsilt), fsilt_sd = sd(fsilt, na.rm = T), 
            fcoarse_mean = mean(fcoarse), fcoarse_sd = sd(fcoarse, na.rm = T), 
            Field.Capacity_mean = mean(Field.Capacity), Field.Capacity_sd = sd(Field.Capacity),
            Wilting.Point_mean = mean(Wilting.Point), Wilting.Point_sd = sd(Wilting.Point), 
            Drainage.Rate_mean = mean(Drainage.Rate), Drainage.Rate_sd = sd(Drainage.Rate))




path_out = "./output_data/" # set save path

fileName = paste(path_out, "NMEG_soil_texture.csv",sep = '')
write.csv(df2, fileName, row.names = F)

#fileName = paste(path_out, "NMEG_soil_texture_avg.csv",sep = '')
#write.csv(df2_avg, fileName, row.names = F)


### coarse material only
df2_coarse <- df2[,c(1,2,3,4,8)]

df2_coarse <- df2_coarse %>%
  rename(fcoarse_hydro = fcoarse)


path_out = "./output_data/" # set save path

fileName = paste(path_out, "coarse_material_hydro.csv",sep = '')
write.csv(df2_coarse, fileName, row.names = F)




