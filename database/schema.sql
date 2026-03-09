-- NMEG Soil Analysis Database Schema
-- Created: 2026-03-05
-- Database: nmeg_soil_db

-- Enable PostGIS extension (already enabled, but including for completeness)
-- CREATE EXTENSION IF NOT EXISTS postgis;

-- ==========================================
-- Sites Table
-- Stores information about sampling sites
-- ==========================================
CREATE TABLE IF NOT EXISTS sites (
    site_id SERIAL PRIMARY KEY,
    site_code VARCHAR(50) UNIQUE NOT NULL,
    site_name VARCHAR(255),
    state VARCHAR(50) DEFAULT 'New Mexico',
    -- Geographic location (PostGIS geometry point - SRID 4326 is WGS84 lat/lon)
    location GEOMETRY(POINT, 4326),
    elevation_m NUMERIC(10, 2),
    description TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Create spatial index on location
CREATE INDEX IF NOT EXISTS idx_sites_location ON sites USING GIST(location);
CREATE INDEX IF NOT EXISTS idx_sites_code ON sites(site_code);

-- ==========================================
-- Samples Table
-- Stores information about individual samples
-- ==========================================
CREATE TABLE IF NOT EXISTS samples (
    sample_id SERIAL PRIMARY KEY,
    sample_code VARCHAR(100) UNIQUE NOT NULL,
    site_id INTEGER REFERENCES sites(site_id) ON DELETE CASCADE,
    site_code VARCHAR(50) NOT NULL,
    hole_number INTEGER NOT NULL,
    depth_interval VARCHAR(20) NOT NULL,
    depth_min_cm INTEGER,
    depth_max_cm INTEGER,
    sampling_date DATE,
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT unique_sample_location UNIQUE(site_code, hole_number, depth_interval)
);

CREATE INDEX IF NOT EXISTS idx_samples_site ON samples(site_id);
CREATE INDEX IF NOT EXISTS idx_samples_site_code ON samples(site_code);
CREATE INDEX IF NOT EXISTS idx_samples_depth ON samples(depth_min_cm, depth_max_cm);

-- ==========================================
-- Soil Texture Table
-- Stores soil texture analysis data
-- ==========================================
CREATE TABLE IF NOT EXISTS soil_texture (
    texture_id SERIAL PRIMARY KEY,
    sample_id INTEGER REFERENCES samples(sample_id) ON DELETE CASCADE,
    sample_code VARCHAR(100) NOT NULL,
    
    -- Particle size fractions (percentages)
    sand_pct NUMERIC(5, 2) CHECK (sand_pct >= 0 AND sand_pct <= 100),
    clay_pct NUMERIC(5, 2) CHECK (clay_pct >= 0 AND clay_pct <= 100),
    silt_pct NUMERIC(5, 2) CHECK (silt_pct >= 0 AND silt_pct <= 100),
    coarse_fraction NUMERIC(5, 4) CHECK (coarse_fraction >= 0 AND coarse_fraction <= 1),
    
    -- Soil water characteristics (cm³ water/cm³ soil)
    field_capacity NUMERIC(6, 4),
    wilting_point NUMERIC(6, 4),
    
    -- Hydraulic properties
    drainage_rate_cm_hr NUMERIC(10, 4),
    
    -- Metadata
    analysis_date DATE,
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT unique_texture_sample UNIQUE(sample_id)
);

CREATE INDEX IF NOT EXISTS idx_texture_sample ON soil_texture(sample_id);
CREATE INDEX IF NOT EXISTS idx_texture_sample_code ON soil_texture(sample_code);

-- ==========================================
-- Soil Water Potential Table
-- Stores WP4 soil water potential measurements
-- ==========================================
CREATE TABLE IF NOT EXISTS soil_water_potential (
    measurement_id SERIAL PRIMARY KEY,
    sample_id INTEGER REFERENCES samples(sample_id) ON DELETE CASCADE,
    sample_code VARCHAR(100) NOT NULL,
    
    -- Water potential and content measurements
    swp_mpa NUMERIC(10, 4),  -- Soil water potential in MPa
    swc_gravimetric NUMERIC(8, 6),  -- Gravimetric soil water content (fraction)
    swc_volumetric NUMERIC(8, 6),   -- Volumetric soil water content (fraction)
    
    -- Metadata
    measurement_date DATE,
    measurement_number INTEGER,  -- Multiple measurements per sample
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_swp_sample ON soil_water_potential(sample_id);
CREATE INDEX IF NOT EXISTS idx_swp_sample_code ON soil_water_potential(sample_code);
CREATE INDEX IF NOT EXISTS idx_swp_value ON soil_water_potential(swp_mpa);

-- ==========================================
-- Views for easier data access
-- ==========================================

-- Complete sample view with all soil properties
CREATE OR REPLACE VIEW v_complete_samples AS
SELECT 
    s.sample_id,
    s.sample_code,
    s.site_code,
    si.site_name,
    si.state,
    ST_X(si.location) as longitude,
    ST_Y(si.location) as latitude,
    si.elevation_m,
    s.hole_number,
    s.depth_interval,
    s.depth_min_cm,
    s.depth_max_cm,
    s.sampling_date,
    st.sand_pct,
    st.clay_pct,
    st.silt_pct,
    st.coarse_fraction,
    st.field_capacity,
    st.wilting_point,
    st.drainage_rate_cm_hr,
    COUNT(swp.measurement_id) as num_swp_measurements,
    AVG(swp.swp_mpa) as avg_swp_mpa,
    AVG(swp.swc_gravimetric) as avg_swc_gravimetric,
    AVG(swp.swc_volumetric) as avg_swc_volumetric
FROM samples s
LEFT JOIN sites si ON s.site_id = si.site_id
LEFT JOIN soil_texture st ON s.sample_id = st.sample_id
LEFT JOIN soil_water_potential swp ON s.sample_id = swp.sample_id
GROUP BY s.sample_id, s.sample_code, s.site_code, si.site_name, si.state, 
         si.location, si.elevation_m, s.hole_number, s.depth_interval, 
         s.depth_min_cm, s.depth_max_cm, s.sampling_date,
         st.sand_pct, st.clay_pct, st.silt_pct, st.coarse_fraction,
         st.field_capacity, st.wilting_point, st.drainage_rate_cm_hr;

-- Site summary view
CREATE OR REPLACE VIEW v_site_summary AS
SELECT 
    si.site_id,
    si.site_code,
    si.site_name,
    ST_X(si.location) as longitude,
    ST_Y(si.location) as latitude,
    si.elevation_m,
    COUNT(DISTINCT s.sample_id) as num_samples,
    COUNT(DISTINCT s.hole_number) as num_holes,
    MIN(s.depth_min_cm) as min_depth_cm,
    MAX(s.depth_max_cm) as max_depth_cm,
    AVG(st.sand_pct) as avg_sand_pct,
    AVG(st.clay_pct) as avg_clay_pct,
    AVG(st.silt_pct) as avg_silt_pct,
    AVG(st.field_capacity) as avg_field_capacity,
    AVG(st.wilting_point) as avg_wilting_point
FROM sites si
LEFT JOIN samples s ON si.site_id = s.site_id
LEFT JOIN soil_texture st ON s.sample_id = st.sample_id
GROUP BY si.site_id, si.site_code, si.site_name, si.location, si.elevation_m;

-- Trigger to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_sites_updated_at BEFORE UPDATE ON sites
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_samples_updated_at BEFORE UPDATE ON samples
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_soil_texture_updated_at BEFORE UPDATE ON soil_texture
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_soil_water_potential_updated_at BEFORE UPDATE ON soil_water_potential
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Grant permissions (assuming current user will be the owner)
-- Uncomment and modify if you need to grant access to other users
-- GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO your_username;
-- GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO your_username;
