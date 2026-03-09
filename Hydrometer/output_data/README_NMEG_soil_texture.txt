Information for NMEG_soil_texture.csv and NMEG_soil_texture_avg.csv

NMEG_soil_texture.csv:
	Columns:
		- sample: The sample name for the soil sample. Designates site name, hole # per site, and interval depth.
		- site: Site name
		- hole: Hole # per site. 1-3 holes were dug at each site. The sites where isotope data were also collected only have 1 hole.
		- depth: Depth interval per hole per site.
		- fsand: Percent sand
		- fclay: Percent clay 
		- fsilt: Percent silt
		- fcoarse: Coarse material fraction
		- Field.Capacity: (cm³ water/cm³ soil) Field capacity was calculated via http://resources.hwb.wales.gov.uk/VTC/env-sci/module2/soils/soilwatr.htm#FC
		- Wilting.Point: (cm³ water/cm³ soil) Wilting point was calculated via http://resources.hwb.wales.gov.uk/VTC/env-sci/module2/soils/soilwatr.htm#FC
		- Drainage.Rate: (cm/hr) Drainage rate was calculated via http://resources.hwb.wales.gov.uk/VTC/env-sci/module2/soils/soilwatr.htm#FC


NMEG_soil_texture_avg.csv: 
Aggregated data (Means and sd of data when there was multiple holes dug at a site)
If we only dug one hole at a site, the data for that site is for one hole in the columns that end in _mean. Columns that end in _sd have NAs for sites with only one hole.
	Columns:
		- site: Site name
		- depth: Depth interval
		- fsand_mean: Percent sand
		- fclay_mean: Percent clay 
		- fsilt_mean: Percent silt 
		- fcoarse_mean: Coarse material fraction
		- Field.Capacity_mean: (cm³ water/cm³ soil) Field capacity was calculated via http://resources.hwb.wales.gov.uk/VTC/env-sci/module2/soils/soilwatr.htm#FC
		- Wilting.Point_mean: (cm³ water/cm³ soil) Wilting point was calculated via http://resources.hwb.wales.gov.uk/VTC/env-sci/module2/soils/soilwatr.htm#FC
		- Drainage.Rate_mean: (cm/hr) Drainage rate was calculated via http://resources.hwb.wales.gov.uk/VTC/env-sci/module2/soils/soilwatr.htm#FC
		- fsand_sd: Percent sand sd
		- fclay_sd: Percent clay sd
		- fsilt_sd: Percent silt sd
		- Field.Capacity_sd: Field capacity sd
		- Wilting.Point_sd: Wilting point sd
		- Drainage.Rate_sd: Drainage rate sd
