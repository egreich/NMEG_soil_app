#!/usr/bin/env python3
"""
NMEG Soil Data Loader
Loads soil texture and water potential data into PostgreSQL database.
"""

import pandas as pd
import psycopg2
from psycopg2.extras import execute_values
import re
import sys
from pathlib import Path

# Database connection parameters
DB_CONFIG = {
    'dbname': 'nmeg_soil_db',
    'user': 'egreich',  # Default PostgreSQL user on macOS
    'password': '',  # No password for local development
    'host': 'localhost',
    'port': '5432'
}

def connect_db():
    """Connect to PostgreSQL database"""
    try:
        conn = psycopg2.connect(**DB_CONFIG)
        print("✓ Connected to database")
        return conn
    except Exception as e:
        print(f"✗ Error connecting to database: {e}")
        sys.exit(1)

def parse_depth_interval(depth_str):
    """Parse depth interval string like '25-30' into min and max cm"""
    try:
        parts = depth_str.split('-')
        if len(parts) == 2:
            return int(parts[0]), int(parts[1])
    except:
        pass
    return None, None

def load_sites(conn, df_texture, df_wp4):
    """Extract and load unique sites from data"""
    # Get unique sites from both datasets
    sites_texture = df_texture[['site']].drop_duplicates()
    sites_wp4 = df_wp4[['site']].drop_duplicates()
    sites = pd.concat([sites_texture, sites_wp4]).drop_duplicates()
    
    cursor = conn.cursor()
    
    # Insert sites
    for site_code in sites['site'].values:
        cursor.execute("""
            INSERT INTO sites (site_code, site_name, state)
            VALUES (%s, %s, %s)
            ON CONFLICT (site_code) DO NOTHING
            RETURNING site_id
        """, (site_code, site_code, 'New Mexico'))
    
    conn.commit()
    print(f"✓ Loaded {len(sites)} sites")
    
    # Return mapping of site_code to site_id
    cursor.execute("SELECT site_code, site_id FROM sites")
    site_mapping = {row[0]: row[1] for row in cursor.fetchall()}
    cursor.close()
    
    return site_mapping

def load_samples(conn, df_texture, df_wp4, site_mapping):
    """Load unique samples from data"""
    # Combine samples from both datasets
    samples_texture = df_texture[['sample', 'site', 'hole', 'depth']].copy()
    samples_wp4 = df_wp4[['sample', 'site', 'hole', 'depth']].copy()
    samples = pd.concat([samples_texture, samples_wp4]).drop_duplicates()
    
    cursor = conn.cursor()
    sample_mapping = {}
    
    for _, row in samples.iterrows():
        sample_code = row['sample']
        site_code = row['site']
        hole = int(row['hole']) if pd.notna(row['hole']) else 1
        depth = row['depth']
        depth_min, depth_max = parse_depth_interval(str(depth))
        
        site_id = site_mapping.get(site_code)
        if site_id is None:
            print(f"⚠ Warning: Site {site_code} not found for sample {sample_code}")
            continue
        
        cursor.execute("""
            INSERT INTO samples (sample_code, site_id, site_code, hole_number, 
                               depth_interval, depth_min_cm, depth_max_cm)
            VALUES (%s, %s, %s, %s, %s, %s, %s)
            ON CONFLICT (sample_code) DO NOTHING
            RETURNING sample_id
        """, (sample_code, site_id, site_code, hole, depth, depth_min, depth_max))
        
        result = cursor.fetchone()
        if result:
            sample_mapping[sample_code] = result[0]
    
    # Get existing samples not returned by INSERT (due to conflict)
    cursor.execute("SELECT sample_code, sample_id FROM samples")
    for row in cursor.fetchall():
        if row[0] not in sample_mapping:
            sample_mapping[row[0]] = row[1]
    
    conn.commit()
    print(f"✓ Loaded {len(sample_mapping)} samples")
    cursor.close()
    
    return sample_mapping

def load_soil_texture(conn, df, sample_mapping):
    """Load soil texture data"""
    cursor = conn.cursor()
    loaded = 0
    
    for _, row in df.iterrows():
        sample_code = row['sample']
        sample_id = sample_mapping.get(sample_code)
        
        if sample_id is None:
            print(f"⚠ Warning: Sample {sample_code} not found for texture data")
            continue
        
        cursor.execute("""
            INSERT INTO soil_texture (
                sample_id, sample_code, sand_pct, clay_pct, silt_pct,
                coarse_fraction, field_capacity, wilting_point, drainage_rate_cm_hr
            )
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s)
            ON CONFLICT (sample_id) DO UPDATE SET
                sand_pct = EXCLUDED.sand_pct,
                clay_pct = EXCLUDED.clay_pct,
                silt_pct = EXCLUDED.silt_pct,
                coarse_fraction = EXCLUDED.coarse_fraction,
                field_capacity = EXCLUDED.field_capacity,
                wilting_point = EXCLUDED.wilting_point,
                drainage_rate_cm_hr = EXCLUDED.drainage_rate_cm_hr,
                updated_at = CURRENT_TIMESTAMP
        """, (
            sample_id, sample_code,
            row['fsand'], row['fclay'], row['fsilt'],
            row['fcoarse'], row['Field.Capacity'], row['Wilting.Point'], row['Drainage.Rate']
        ))
        loaded += 1
    
    conn.commit()
    print(f"✓ Loaded {loaded} soil texture records")
    cursor.close()

def load_soil_water_potential(conn, df, sample_mapping):
    """Load soil water potential data"""
    cursor = conn.cursor()
    loaded = 0
    
    # Group by sample to number measurements
    for sample_code in df['sample'].unique():
        sample_df = df[df['sample'] == sample_code].copy()
        sample_id = sample_mapping.get(sample_code)
        
        if sample_id is None:
            print(f"⚠ Warning: Sample {sample_code} not found for WP4 data")
            continue
        
        for idx, (_, row) in enumerate(sample_df.iterrows(), 1):
            cursor.execute("""
                INSERT INTO soil_water_potential (
                    sample_id, sample_code, swp_mpa, swc_gravimetric, 
                    swc_volumetric, measurement_number
                )
                VALUES (%s, %s, %s, %s, %s, %s)
            """, (
                sample_id, sample_code,
                row['SWP'], row['SWC_grav'], row['SWC_vol'], idx
            ))
            loaded += 1
    
    conn.commit()
    print(f"✓ Loaded {loaded} soil water potential measurements")
    cursor.close()

def main():
    """Main data loading function"""
    print("=" * 60)
    print("NMEG Soil Data Loader")
    print("=" * 60)
    
    # Define file paths
    base_path = Path(__file__).parent.parent
    texture_file = base_path / 'Hydrometer' / 'NMEG_soil_texture.csv'
    wp4_file = base_path / 'WP4' / 'output_data' / 'NMEG_WP4_data.csv'
    
    # Check files exist
    if not texture_file.exists():
        print(f"✗ Error: Texture file not found: {texture_file}")
        sys.exit(1)
    if not wp4_file.exists():
        print(f"✗ Error: WP4 file not found: {wp4_file}")
        sys.exit(1)
    
    # Load CSV files
    print(f"\nLoading data files...")
    df_texture = pd.read_csv(texture_file)
    df_wp4 = pd.read_csv(wp4_file)
    print(f"✓ Loaded {len(df_texture)} texture records")
    print(f"✓ Loaded {len(df_wp4)} WP4 measurements")
    
    # Connect to database
    print(f"\nConnecting to database...")
    conn = connect_db()
    
    try:
        # Load data in order (respecting foreign key constraints)
        print(f"\nLoading data into database...")
        site_mapping = load_sites(conn, df_texture, df_wp4)
        sample_mapping = load_samples(conn, df_texture, df_wp4, site_mapping)
        load_soil_texture(conn, df_texture, sample_mapping)
        load_soil_water_potential(conn, df_wp4, sample_mapping)
        
        print("\n" + "=" * 60)
        print("✓ Data loading completed successfully!")
        print("=" * 60)
        
        # Print summary
        cursor = conn.cursor()
        cursor.execute("SELECT COUNT(*) FROM sites")
        print(f"\nDatabase summary:")
        print(f"  Sites: {cursor.fetchone()[0]}")
        cursor.execute("SELECT COUNT(*) FROM samples")
        print(f"  Samples: {cursor.fetchone()[0]}")
        cursor.execute("SELECT COUNT(*) FROM soil_texture")
        print(f"  Texture records: {cursor.fetchone()[0]}")
        cursor.execute("SELECT COUNT(*) FROM soil_water_potential")
        print(f"  Water potential measurements: {cursor.fetchone()[0]}")
        cursor.close()
        
    except Exception as e:
        print(f"\n✗ Error loading data: {e}")
        conn.rollback()
        sys.exit(1)
    finally:
        conn.close()
        print("\n✓ Database connection closed")

if __name__ == "__main__":
    main()
