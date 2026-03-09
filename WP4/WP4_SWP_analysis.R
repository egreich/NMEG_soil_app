### Workflow for processing WP4 data

# Set working directory
setwd("~/Documents/Emma/NAU/NMfluxtowers/NMEG_soil_analysis/WP4") # this path will change for your code

# Import the packages you'll need (you might have to install.packages("name_of_package") first)
library(tidyverse)

# Read in the csv file (you can also do this directly from google sheets with another package - look in the 'Links' document)
dataIN = read.csv("WP4data.csv")


### Processing data sheet

# Grab the rows you want (there may be too many blank rows at the end when importing a csv file)
#dataIN = dataIN[1:632,] # df[rows,columns]

# if the new weight measurement is missing, replace the incorrectly calculated value with the start_SWC, which is an approximation of the actual SWC
# we fix the NAs later in the script
dataIN$SWC..based.on.new.weight.1 <- ifelse(is.na(dataIN$Weight.of.sample.and.cup.after.reading.1), dataIN$Actual.SWC.fraction.., dataIN$SWC..based.on.new.weight.1)
dataIN$SWC..based.on.new.weight.2 <- ifelse(is.na(dataIN$Weight.of.sample.and.cup.after.reading.2), dataIN$Actual.SWC.fraction.., dataIN$SWC..based.on.new.weight.2)
dataIN$SWC..based.on.new.weight.3 <- ifelse(is.na(dataIN$Weight.of.sample.and.cup.after.reading.3), dataIN$Actual.SWC.fraction.., dataIN$SWC..based.on.new.weight.3)
dataIN$SWC..based.on.new.weight.4 <- ifelse(is.na(dataIN$Weight.of.sample.and.cup.after.reading.4), dataIN$Actual.SWC.fraction.., dataIN$SWC..based.on.new.weight.4)

col_to_remove <- c(2:14, 16, 18, 21, 24, 27, 31)

# Grab the columns you want
d_coarse <- dataIN[,c(1,7)]
dataIN2 <- dataIN[,-col_to_remove]

# Rename columns
dataIN2 <- dataIN2 %>% # piping
  rename(sample = 1, start_SWC = 2, SWP1 = 3, SWC1 = 4, SWP2 = 5, SWC2 = 6, SWP3 = 7, SWC3 = 8, SWP4 = 9, SWC4 = 10)

# Replace strange characters with NA
dataIN2[dataIN2 == "#DIV/0!"] <- NA

dataIN2[,c(2:10)] <- lapply(dataIN2[,c(2:10)],as.numeric)


### Here we are combining all SWP columns into one and all SWC columns into one
  # separate into four dataframes
WUE1 <- dataIN2 %>%
  select(1,2,3,4) %>%
  rename(SWP = SWP1, SWC = SWC1)

WUE2 <- dataIN2 %>%
  select(1,2,5,6) %>%
  rename(SWP = SWP2, SWC = SWC2)

WUE3 <- dataIN2 %>%
  select(1,2,7,8) %>%
  rename(SWP = SWP3, SWC = SWC3)

WUE4 <- dataIN2 %>%
  select(1,2,9,10) %>%
  rename(SWP = SWP4, SWC = SWC4)
  
  # combine all four data frames by their rows
df_WUE <- rbind(WUE1, WUE2, WUE3, WUE4)

df_WUE <- df_WUE[!is.na(df_WUE$SWP), ] # remove missing SWP data

df_WUE$SWC <- ifelse(is.na(df_WUE$SWC), df_WUE$start_SWC, df_WUE$SWC) # if the SWC is missing, replace the NA with the start_SWC, which is an approximation of the actual SWC

df_WUE$SWC <- ifelse(df_WUE$SWC < 0, df_WUE$start_SWC, df_WUE$SWC) # if the SWC is negative, that means it was input wrong, replace the NA with the start_SWC

df_WUE <- df_WUE[,-2]

df_WUE[df_WUE == " US-Vcm-1-50-60"] <- "US-Vcm-1-50-60" # there was a typo (an extra space) in one of the entries, and this renames it
#US- Wjs-1-30-40
df_WUE[df_WUE == "US- Wjs-1-30-40"] <- "US-Wjs-1-30-40"

sample_names <- c(unique(df_WUE$sample)) # a list of samples

sample_names_ses <- ifelse(grepl("Ses", sample_names)==T, sample_names, NA)
sample_names_ses <- na.omit(sample_names_ses)

sample_names_seg <- ifelse(grepl("Seg", sample_names)==T, sample_names, NA)
sample_names_seg <- na.omit(sample_names_seg)

sample_names_wjs <- ifelse(grepl("Wjs", sample_names)==T, sample_names, NA)
sample_names_wjs <- na.omit(sample_names_wjs)

sample_names_mpj <- ifelse(grepl("Mpj", sample_names)==T, sample_names, NA)
sample_names_mpj <- na.omit(sample_names_mpj)

sample_names_vcp <- ifelse(grepl("Vcp", sample_names)==T, sample_names, NA)
sample_names_vcp <- na.omit(sample_names_vcp)

sample_names_vcm <- ifelse(grepl("Vcm", sample_names)==T, sample_names, NA)
sample_names_vcm <- na.omit(sample_names_vcm)

sample_names_vcs <- ifelse(grepl("Vcs", sample_names)==T, sample_names, NA)
sample_names_vcs <- na.omit(sample_names_vcs)


# Make depth, site, and hole number columns
df_WUE2 <- df_WUE %>% mutate(site = substr(sample,1L,6L),
                         hole = substr(sample,8L,8L),
                         depth = substr(sample,10L,14L)) # extract first character

# reorder columns
df_WUE2 <- df_WUE2[,c(1,4,5,6,2,3)]

# Convert gravimetric SWC to volumetric SWC by multiplying by the bulk density

df_WUE3 <- df_WUE2

df_WUE3$SWC_vol <- NA
for (i in c(1:nrow(df_WUE3))){
  
  if(is.na(df_WUE3$SWC_vol[i])){
    
    if(df_WUE3$site[i] == "US-Seg"){
      
      if(df_WUE3$depth[i] == "0-5"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.4
      }
      
      if(df_WUE3$depth[i] == "5-10"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.4 + 1.61)/2)
      }
      
      if(df_WUE3$depth[i] == "10-15"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.61
      }
      
      if(df_WUE3$depth[i] == "15-20"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.61 + 1.71)/2)
      }
      
      if(df_WUE3$depth[i] == "20-25"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.71
      }
      
      if(df_WUE3$depth[i] == "25-30"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.71 + 1.75)/2)
      }
      
      if(df_WUE3$depth[i] == "30-40"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.75
      }
      
      if(df_WUE3$depth[i] == "40-50"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.7 + 1.75)/2)
      }
      
      if(df_WUE3$depth[i] == "50-60"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.7
      }
      
    }
    
    if(df_WUE2$site[i] == "US-Ses"){
      
      if(df_WUE3$depth[i] == "0-5"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.33
      }
      
      if(df_WUE3$depth[i] == "5-10"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.33 + 1.43)/2)
      }
      
      if(df_WUE3$depth[i] == "10-15"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.43
      }
      
      if(df_WUE3$depth[i] == "15-20"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.43 + 1.52)/2)
      }
      
      if(df_WUE3$depth[i] == "20-25"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.52
      }
      
      if(df_WUE3$depth[i] == "25-30"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.52 + 1.67)/2)
      }
      
      if(df_WUE3$depth[i] == "30-40"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.67
      }
      
      if(df_WUE3$depth[i] == "40-50"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.67 + 1.62)/2)
      }
      
      if(df_WUE3$depth[i] == "50-60"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.62
      }
      
    }
    
    if(df_WUE2$site[i] == "US-Wjs"){
      
      if(df_WUE3$depth[i] == "0-5"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.72
      }
      
      if(df_WUE3$depth[i] == "5-10"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.72 + 1.6)/2)
      }
      
      if(df_WUE3$depth[i] == "10-15"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.72 + 1.6)/2)
      }
      
      if(df_WUE3$depth[i] == "15-20"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.72 + 1.6)/2)
      }
      
      if(df_WUE3$depth[i] == "20-25"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.72 + 1.6)/2)
      }
      
      if(df_WUE3$depth[i] == "25-30"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.72 + 1.6)/2)
      }
      
      if(df_WUE3$depth[i] == "30-40"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.6
      }
      
      if(df_WUE3$depth[i] == "40-50"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.58
      }
      
      if(df_WUE3$depth[i] == "50-60"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.58
      }
      
    }
    
    if(df_WUE2$site[i] == "US-Mpj"){
      
      if(df_WUE3$depth[i] == "0-5"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.14
      }
      
      if(df_WUE3$depth[i] == "5-10"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.14 + 1.16)/2)
      }
      
      if(df_WUE3$depth[i] == "10-15"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.15 + 1.17)/2)
      }
      
      if(df_WUE3$depth[i] == "15-20"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.17
      }
      
      if(df_WUE3$depth[i] == "20-25"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.17
      }
      
      if(df_WUE3$depth[i] == "25-30"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.175
      }
      
      if(df_WUE3$depth[i] == "30-40"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.18 + 1.34)/2)
      }
      
      if(df_WUE3$depth[i] == "40-50"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.34 + 1.31)/2)
      }
      
      if(df_WUE3$depth[i] == "50-60"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.31
      }
      
    }
    
    if(df_WUE2$site[i] == "US-Vcp"){
      
      if(df_WUE3$depth[i] == "0-5"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.07
      }
      
      if(df_WUE3$depth[i] == "5-10"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.07
      }
      
      if(df_WUE3$depth[i] == "10-15"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.48+1.07)/2)
      }
      
      if(df_WUE3$depth[i] == "15-20"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.48
      }
      
      if(df_WUE3$depth[i] == "20-25"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.48
      }
      
      if(df_WUE3$depth[i] == "25-30"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.48+1.40)/2)
      }
      
      if(df_WUE3$depth[i] == "30-40"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.40
      }
      
      if(df_WUE3$depth[i] == "40-50"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.40
      }
      
      if(df_WUE3$depth[i] == "50-60"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.40
      }
      
    }
    
    if(df_WUE2$site[i] == "US-Vcm"){
      
      if(df_WUE3$depth[i] == "0-5"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.35
      }
      
      if(df_WUE3$depth[i] == "5-10"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.35
      }
      
      if(df_WUE3$depth[i] == "10-15"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.345
      }
      
      if(df_WUE3$depth[i] == "15-20"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.34
      }
      
      if(df_WUE3$depth[i] == "20-25"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.34
      }
      
      if(df_WUE3$depth[i] == "25-30"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.34+1.55)/2)
      }
      
      if(df_WUE3$depth[i] == "30-40"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.34+1.55)/2)
      }
      
      if(df_WUE3$depth[i] == "40-50"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.55
      }
      
      if(df_WUE3$depth[i] == "50-60"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.55
      }
      
    }
    
    if(df_WUE2$site[i] == "US-Vcs"){
      
      if(df_WUE3$depth[i] == "0-5"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.07
      }
      
      if(df_WUE3$depth[i] == "5-10"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.07
      }
      
      if(df_WUE3$depth[i] == "10-15"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.48+1.07)/2)
      }
      
      if(df_WUE3$depth[i] == "15-20"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.48
      }
      
      if(df_WUE3$depth[i] == "20-25"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.48
      }
      
      if(df_WUE3$depth[i] == "25-30"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*((1.48+1.40)/2)
      }
      
      if(df_WUE3$depth[i] == "30-40"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.4
      }
      
      if(df_WUE3$depth[i] == "40-50"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.4
      }
      
      if(df_WUE3$depth[i] == "50-60"){
        df_WUE3$SWC_vol[i] = df_WUE3$SWC[i]*1.4
      }
      
    }
    
  }
  
}

#rename columns
df_WUE3 <- df_WUE3 %>%
  rename(SWC_grav = SWC)

path_out = "~/Documents/Emma/NAU/NMfluxtowers/NMEG_soil_analysis/WP4/output_data/" # set save path

fileName = paste(path_out, "NMEG_WP4_data.csv",sep = '')
write.csv(df_WUE3, fileName, row.names = F)


### coarse material

# Rename columns
d_coarse <- d_coarse %>% # piping
  rename(sample = 1, fcoarse_WP4 = 2)

d_coarse[d_coarse == " US-Vcm-1-50-60"] <- "US-Vcm-1-50-60" # there was a typo (an extra space) in one of the entries, and this renames it
d_coarse[d_coarse == "US- Wjs-1-30-40"] <- "US-Wjs-1-30-40"

# Make depth, site, and hole number columns
d_coarse <- d_coarse %>% mutate(site = substr(sample,1L,6L),
                             hole = substr(sample,8L,8L),
                             depth = substr(sample,10L,14L)) # extract first character

# reorder columns
d_coarse <- d_coarse[,c(1,3,4,5,2)]

# unique site-depths
d_coarse2 <- d_coarse %>%
  distinct(sample, .keep_all = TRUE)

path_out = "~/Documents/Emma/NAU/NMfluxtowers/NMEG_soil_analysis/coarse_material/" # set save path

fileName = paste(path_out, "coarse_material_WP4.csv",sep = '')
write.csv(d_coarse2, fileName, row.names = F)







############################################################################

# you can ignore this, this is for curve fitting
df_site <- NA
b1 <- NA
nl_form <- NA
p <- list()
y <- NA
x <- NA
for (i in 1:length(sample_names)){
  site_depth <- sample_names[i]
  df_site <- df_WUE[df_WUE$sample == site_depth,]
  
  y <- df_site$SWP
  x <- df_site$SWC
  
  lm1 <- lm(y ~ x)
  nls1 <- nls(y ~ (a + b*x), start = setNames(coef(lm1), c("a", "b")))
  aic1 <- AIC(nls1)
  
  lm2 <- lm(y ~ log(x))
  nls2 <- nls(y ~ (a + b*log(x)), start = setNames(coef(lm2), c("a", "b")))
  aic2 <- AIC(nls2)
  
  lm3.1 <- lm(y ~ x) 
  aic3.1 <- AIC(lm3.1)
  
  lm3.2 <- lm(y ~ poly(x, 2))
  aic3.2 <- AIC(lm3.2)
  
  lm3.3 <- lm(y ~ poly(x, 3))
  aic3.3 <- AIC(lm3.3)
  
  aic <- ifelse(aic1 < aic2, aic1, aic2)
  aic <- ifelse(aic < aic3.1, aic, aic3.1)
  aic <- ifelse(aic < aic3.2, aic, aic3.2)
  aic <- ifelse(aic < aic3.3, aic, aic3.3)
  
  nls_final <- ifelse(aic == aic1, nls1, nls1)
  nls_final <- ifelse(aic == aic2, nls2, nls_final)
  nls_final <- ifelse(aic == aic3.1, lm3.1, nls_final)
  nls_final <- ifelse(aic == aic3.2, lm3.2, nls_final)
  nls_final <- ifelse(aic == aic3.3, lm3.3, nls_final)
  
  nl_form[i] <- nls_final
  
}





# Graph
###########################################
df_WUE <- df_WUE3 %>%
  rename(SWC = SWC_vol)
df_site <- NA
plist <- list()
sample_names_plot <- sample_names_vcm
for (i in 1:length(sample_names_plot)){
  site_depth <- sample_names_plot[i]
  df_site <- df_WUE[df_WUE$sample == site_depth,]
  
  plist[[i]] <- ggplot(df_site) +
    geom_point(aes(SWC,SWP)) +
    labs(title = site_depth, y = "SWP", x = "SWC_vol") +
    theme(legend.position = "top",
          legend.text=element_text(size=9),
          text = element_text(size=9),
          panel.background = element_rect(fill="white"),
          axis.line = element_line(color = "black"),
          axis.text.x = element_text(colour="black"),
          plot.title = element_text(hjust = 0.5))
    
}

library(gridExtra)
n <- length(plist)
nCol <- floor(sqrt(n))
do.call("grid.arrange", c(plist, ncol=nCol))


#####################################







df_WUE_bf <- data.frame(sample = sample_names, b1 = b1)



 
site_depth <- sample_names[70]
df_site <- df_WUE[df_WUE$sample == site_depth,]
lm_start <- lm(SWP ~ SWC, data = df_site)
b1_start <- lm_start$coefficients[2]
fit <- lm(SWP ~ SWC, data = df_site)

p <- ggplot(df_site) +
  geom_point(aes(SWC,SWP)) +
  geom_line(aes(SWC, predict(fit))) +
  labs(title = site_depth, y = "SWP", x = "SWC") +
  theme(legend.position = "top",
        legend.text=element_text(size=12),
        text = element_text(size=16),
        panel.background = element_rect(fill="white"),
        axis.line = element_line(color = "black"),
        axis.text.x = element_text(colour="black"),
        plot.title = element_text(hjust = 0.5))
p









