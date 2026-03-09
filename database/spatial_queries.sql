-- ============================================
-- SPATIAL QUERIES - Now Available!
-- PostGIS spatial analysis examples for NMEG sites
-- ============================================

-- View all site locations
SELECT 
    site_code,
    CAST(ST_Y(location) AS NUMERIC(10,6)) as latitude,
    CAST(ST_X(location) AS NUMERIC(10,6)) as longitude
FROM sites
ORDER BY site_code;

-- ============================================
-- DISTANCE CALCULATIONS
-- ============================================

-- Calculate distances between all site pairs
SELECT 
    a.site_code as site_a,
    b.site_code as site_b,
    CAST(
        ST_Distance(
            a.location::geography,
            b.location::geography
        ) / 1000 AS NUMERIC(10, 2)
    ) as distance_km
FROM sites a
CROSS JOIN sites b
WHERE a.site_id < b.site_id
ORDER BY distance_km;

-- Closest and farthest site pairs
WITH distances AS (
    SELECT 
        a.site_code as site_a,
        b.site_code as site_b,
        ST_Distance(
            a.location::geography,
            b.location::geography
        ) / 1000 as distance_km
    FROM sites a
    CROSS JOIN sites b
    WHERE a.site_id < b.site_id
)
SELECT 'Closest' as type, site_a, site_b, CAST(distance_km AS NUMERIC(10,2)) as km
FROM distances
ORDER BY distance_km
LIMIT 1
UNION ALL
SELECT 'Farthest', site_a, site_b, CAST(distance_km AS NUMERIC(10,2))
FROM distances
ORDER BY distance_km DESC
LIMIT 1;

-- ============================================
-- GEOGRAPHIC CENTER
-- ============================================

-- Find the geographic center (centroid) of all sites
SELECT 
    CAST(ST_Y(ST_Centroid(ST_Collect(location))) AS NUMERIC(10,6)) as center_lat,
    CAST(ST_X(ST_Centroid(ST_Collect(location))) AS NUMERIC(10,6)) as center_lon,
    'New Mexico' as description
FROM sites
WHERE location IS NOT NULL;

-- ============================================
-- PROXIMITY ANALYSIS
-- ============================================

-- Find all sites within 50km of a specific location (e.g., Santa Fe)
-- Santa Fe coordinates: 35.6870, -105.9378
SELECT 
    site_code,
    CAST(
        ST_Distance(
            location::geography,
            ST_SetSRID(ST_MakePoint(-105.9378, 35.6870), 4326)::geography
        ) / 1000 AS NUMERIC(10,2)
    ) as distance_from_santa_fe_km
FROM sites
WHERE ST_DWithin(
    location::geography,
    ST_SetSRID(ST_MakePoint(-105.9378, 35.6870), 4326)::geography,
    50000  -- 50km in meters
)
ORDER BY distance_from_santa_fe_km;

-- Find all sites within 100km of Albuquerque
-- Albuquerque coordinates: 35.0844, -106.6504
SELECT 
    site_code,
    CAST(ST_Y(location) AS NUMERIC(10,6)) as lat,
    CAST(ST_X(location) AS NUMERIC(10,6)) as lon,
    CAST(
        ST_Distance(
            location::geography,
            ST_SetSRID(ST_MakePoint(-106.6504, 35.0844), 4326)::geography
        ) / 1000 AS NUMERIC(10,2)
    ) as distance_from_abq_km
FROM sites
WHERE ST_DWithin(
    location::geography,
    ST_SetSRID(ST_MakePoint(-106.6504, 35.0844), 4326)::geography,
    100000  -- 100km in meters
)
ORDER BY distance_from_abq_km;

-- ============================================
-- BOUNDING BOX QUERIES
-- ============================================

-- Get bounding box of all sites
SELECT 
    CAST(ST_YMin(ST_Extent(location)) AS NUMERIC(10,6)) as min_lat,
    CAST(ST_YMax(ST_Extent(location)) AS NUMERIC(10,6)) as max_lat,
    CAST(ST_XMin(ST_Extent(location)) AS NUMERIC(10,6)) as min_lon,
    CAST(ST_XMax(ST_Extent(location)) AS NUMERIC(10,6)) as max_lon,
    CAST(
        ST_Distance(
            ST_SetSRID(
                ST_MakePoint(ST_XMin(ST_Extent(location)), ST_YMin(ST_Extent(location))), 
                4326
            )::geography,
            ST_SetSRID(
                ST_MakePoint(ST_XMax(ST_Extent(location)), ST_YMax(ST_Extent(location))), 
                4326
            )::geography
        ) / 1000 AS NUMERIC(10,2)
    ) as diagonal_distance_km
FROM sites;

-- Find sites in a specific geographic region (bounding box)
-- Example: North-central New Mexico
SELECT 
    site_code,
    CAST(ST_Y(location) AS NUMERIC(10,6)) as lat,
    CAST(ST_X(location) AS NUMERIC(10,6)) as lon
FROM sites
WHERE location && ST_MakeEnvelope(-107, 35, -105, 36, 4326)
ORDER BY site_code;

-- ============================================
-- NEAREST NEIGHBOR ANALYSIS
-- ============================================

-- For each site, find its nearest neighbor
SELECT DISTINCT ON (a.site_code)
    a.site_code,
    b.site_code as nearest_neighbor,
    CAST(
        ST_Distance(
            a.location::geography,
            b.location::geography
        ) / 1000 AS NUMERIC(10,2)
    ) as distance_km
FROM sites a
CROSS JOIN sites b
WHERE a.site_id != b.site_id
ORDER BY a.site_code, ST_Distance(a.location, b.location);

-- ============================================
-- SPATIAL JOIN WITH SOIL DATA
-- ============================================

-- Get soil properties with geographic coordinates
SELECT 
    s.site_code,
    CAST(ST_Y(si.location) AS NUMERIC(10,6)) as latitude,
    CAST(ST_X(si.location) AS NUMERIC(10,6)) as longitude,
    COUNT(DISTINCT sa.sample_id) as num_samples,
    CAST(AVG(st.sand_pct) AS NUMERIC(5,2)) as avg_sand_pct,
    CAST(AVG(st.clay_pct) AS NUMERIC(5,2)) as avg_clay_pct,
    CAST(AVG(st.field_capacity) AS NUMERIC(6,4)) as avg_field_capacity
FROM sites si
LEFT JOIN samples sa ON si.site_id = sa.site_id
LEFT JOIN soil_texture st ON sa.sample_id = st.sample_id
WHERE si.location IS NOT NULL
GROUP BY s.site_code, si.location
ORDER BY s.site_code;

-- Create a view combining spatial and soil data
CREATE OR REPLACE VIEW v_sites_with_coordinates AS
SELECT 
    si.site_id,
    si.site_code,
    si.site_name,
    si.location,
    CAST(ST_Y(si.location) AS NUMERIC(10,6)) as latitude,
    CAST(ST_X(si.location) AS NUMERIC(10,6)) as longitude,
    si.elevation_m,
    COUNT(DISTINCT sa.sample_id) as num_samples,
    CAST(AVG(st.sand_pct) AS NUMERIC(5,2)) as avg_sand_pct,
    CAST(AVG(st.clay_pct) AS NUMERIC(5,2)) as avg_clay_pct,
    CAST(AVG(st.silt_pct) AS NUMERIC(5,2)) as avg_silt_pct,
    CAST(AVG(st.field_capacity) AS NUMERIC(6,4)) as avg_field_capacity,
    CAST(AVG(st.wilting_point) AS NUMERIC(6,4)) as avg_wilting_point,
    CAST(AVG(st.drainage_rate_cm_hr) AS NUMERIC(8,4)) as avg_drainage_rate
FROM sites si
LEFT JOIN samples sa ON si.site_id = sa.site_id
LEFT JOIN soil_texture st ON sa.sample_id = st.sample_id
WHERE si.location IS NOT NULL
GROUP BY si.site_id, si.site_code, si.site_name, si.location, si.elevation_m;

-- Use the new view
SELECT * FROM v_sites_with_coordinates ORDER BY site_code;

-- ============================================
-- EXPORT FOR MAPPING APPLICATIONS
-- ============================================

-- GeoJSON format for web mapping (point features)
SELECT 
    jsonb_build_object(
        'type', 'FeatureCollection',
        'features', jsonb_agg(
            jsonb_build_object(
                'type', 'Feature',
                'geometry', ST_AsGeoJSON(location)::jsonb,
                'properties', jsonb_build_object(
                    'site_code', site_code,
                    'site_name', site_name,
                    'num_samples', num_samples,
                    'avg_sand_pct', avg_sand_pct,
                    'avg_clay_pct', avg_clay_pct,
                    'avg_field_capacity', avg_field_capacity
                )
            )
        )
    ) as geojson
FROM v_sites_with_coordinates;

-- Simple coordinates export for plotting
SELECT 
    site_code,
    CAST(ST_Y(location) AS NUMERIC(10,6)) as lat,
    CAST(ST_X(location) AS NUMERIC(10,6)) as lon,
    num_samples,
    avg_sand_pct,
    avg_clay_pct
FROM v_sites_with_coordinates
ORDER BY site_code;

-- ============================================
-- SPATIAL STATISTICS
-- ============================================

-- Average distance between sites
SELECT 
    CAST(AVG(
        ST_Distance(a.location::geography, b.location::geography) / 1000
    ) AS NUMERIC(10,2)) as avg_distance_km,
    CAST(MIN(
        ST_Distance(a.location::geography, b.location::geography) / 1000
    ) AS NUMERIC(10,2)) as min_distance_km,
    CAST(MAX(
        ST_Distance(a.location::geography, b.location::geography) / 1000
    ) AS NUMERIC(10,2)) as max_distance_km
FROM sites a
CROSS JOIN sites b
WHERE a.site_id < b.site_id;

-- Area covered by sites (convex hull)
SELECT 
    CAST(
        ST_Area(ST_ConvexHull(ST_Collect(location))::geography) / 1000000 
        AS NUMERIC(10,2)
    ) as area_km2,
    CAST(
        ST_Perimeter(ST_ConvexHull(ST_Collect(location))::geography) / 1000 
        AS NUMERIC(10,2)
    ) as perimeter_km
FROM sites
WHERE location IS NOT NULL;
