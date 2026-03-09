# NMEG Soil Analysis Database

A PostgreSQL database with PostGIS extension for storing and analyzing soil data from New Mexico sampling sites.

## Database Overview

**Database Name:** `nmeg_soil_db`  
**PostgreSQL Version:** 17  
**Extensions:** PostGIS 3.6.2

### Current Data
- **Sites:** 7 sampling locations in New Mexico
- **Samples:** 135 soil samples from different holes and depth intervals
- **Soil Texture Records:** 134 measurements
- **Water Potential Measurements:** 1,149 WP4 measurements

## Database Schema

### Tables

| Table | Size | Contents |
|-------|------|----------|
| spatial_ref_sys | 7.1 MB | PostGIS coordinate reference systems |
| ecoregions | 1.3 MB | EPA Level III Ecoregion polygons (8 regions) |
| soil_water_potential | 344 KB | 1,149 water potential measurements |
| samples | 144 KB | 135 soil samples |
| soil_texture | 120 KB | 134 texture records |
| sites | 72 KB | 7 sampling sites |

#### 1. `sites`
Stores information about sampling sites with geographic coordinates (PostGIS geometry).

**Columns:**
- `site_id` (PK) - Auto-incrementing ID
- `site_code` - Unique site identifier (e.g., "US-Vcp")
- `site_name` - Full site name
- `state` - State location (defaults to "New Mexico")
- `location` - PostGIS POINT geometry (SRID 4326 - WGS84 lat/lon)
- `elevation_m` - Elevation in meters
- `description` - Site description
- `created_at`, `updated_at` - Timestamps

**Indexes:**
- Spatial index on `location` (GIST)
- Index on `site_code`

#### 2. `samples`
Individual soil samples with site, hole, and depth information.

**Columns:**
- `sample_id` (PK) - Auto-incrementing ID
- `sample_code` - Unique sample identifier (e.g., "US-Vcp-3-25-30")
- `site_id` (FK) - References `sites.site_id`
- `site_code` - Site code
- `hole_number` - Hole number at site (1-3)
- `depth_interval` - Depth range (e.g., "25-30")
- `depth_min_cm`, `depth_max_cm` - Depth bounds in cm
- `sampling_date` - Date of sampling
- `notes` - Additional notes
- `created_at`, `updated_at` - Timestamps

**Constraints:**
- Unique constraint on (`site_code`, `hole_number`, `depth_interval`)

#### 3. `soil_texture`
Soil texture analysis data from hydrometer method.

**Columns:**
- `texture_id` (PK) - Auto-incrementing ID
- `sample_id` (FK) - References `samples.sample_id`
- `sample_code` - Sample identifier
- `sand_pct` - Sand percentage (0-100)
- `clay_pct` - Clay percentage (0-100)
- `silt_pct` - Silt percentage (0-100)
- `coarse_fraction` - Coarse material fraction (0-1)
- `field_capacity` - Field capacity (cm³ water/cm³ soil)
- `wilting_point` - Wilting point (cm³ water/cm³ soil)
- `drainage_rate_cm_hr` - Drainage rate (cm/hr)
- `analysis_date` - Date of analysis
- `notes` - Additional notes
- `created_at`, `updated_at` - Timestamps

#### 4. `soil_water_potential`
WP4 soil water potential measurements.

**Columns:**
- `measurement_id` (PK) - Auto-incrementing ID
- `sample_id` (FK) - References `samples.sample_id`
- `sample_code` - Sample identifier
- `swp_mpa` - Soil water potential (MPa)
- `swc_gravimetric` - Gravimetric soil water content (fraction)
- `swc_volumetric` - Volumetric soil water content (fraction)
- `measurement_date` - Date of measurement
- `measurement_number` - Sequential measurement number per sample
- `notes` - Additional notes
- `created_at`, `updated_at` - Timestamps

### Views

#### `v_complete_samples`
Combines all sample data with texture and aggregated water potential data.

#### `v_site_summary`
Aggregates data by site showing averages and sample counts.


