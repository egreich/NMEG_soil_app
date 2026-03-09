#!/usr/bin/env python3
"""
Load EPA Level III Ecoregions shapefile into PostGIS
"""

import subprocess
import psycopg2
import sys
from pathlib import Path

DB_CONFIG = {
    'dbname': 'nmeg_soil_db',
    'user': 'egreich',
    'password': '',
    'host': 'localhost',
    'port': '5432'
}

def load_ecoregions():
    """Load ecoregion shapefile into PostGIS"""
    
    # Find the shapefile
    spatial_dir = Path(__file__).parent.parent / "spatial_data" / "nm_eco_l3"
    shp_file = spatial_dir / "nm_eco_l3.shp"
    
    if not shp_file.exists():
        print(f"❌ Shapefile not found: {shp_file}")
        sys.exit(1)
    
    print(f"Found shapefile: {shp_file}")
    
    # Drop existing table
    print("\nDropping existing ecoregions table if it exists...")
    try:
        conn = psycopg2.connect(**DB_CONFIG)
        cur = conn.cursor()
        cur.execute("DROP TABLE IF EXISTS ecoregions CASCADE;")
        conn.commit()
        cur.close()
        conn.close()
        print("✓ Existing table dropped")
    except Exception as e:
        print(f"⚠️  Warning: {e}")
    
    # Use shp2pgsql to convert shapefile to SQL
    print("\nConverting shapefile to PostGIS format...")
    try:
        # First, try with ESRI:102039 (USA Contiguous Albers Equal Area Conic)
        # The data needs to be reprojected from Albers to WGS84
        print("  Shapefile is in Albers Equal Area Conic projection")
        print("  Reprojecting to EPSG:4326 (WGS84)...")
        
        # Run shp2pgsql command with source projection
        # Use -s 5070:4326 to transform from Albers to WGS84
        result = subprocess.run([
            'shp2pgsql',
            '-s', '5070:4326',  # Transform from EPSG:5070 to EPSG:4326
            '-I',               # Create spatial index
            '-c',               # Create new table
            str(shp_file),
            'ecoregions'
        ], capture_output=True, text=True)
        
        if result.returncode != 0:
            print(f"❌ shp2pgsql failed: {result.stderr}")
            sys.exit(1)
        
        sql_commands = result.stdout
        print("✓ Conversion successful")
        
        # Load into PostgreSQL
        print("\nLoading data into PostgreSQL...")
        conn = psycopg2.connect(**DB_CONFIG)
        cur = conn.cursor()
        cur.execute(sql_commands)
        conn.commit()
        
        # Verify
        cur.execute("SELECT COUNT(*) FROM ecoregions;")
        count = cur.fetchone()[0]
        print(f"✓ Loaded {count} ecoregion polygons")
        
        # Show what columns we have
        cur.execute("""
            SELECT column_name 
            FROM information_schema.columns 
            WHERE table_name = 'ecoregions'
            ORDER BY ordinal_position;
        """)
        columns = [row[0] for row in cur.fetchall()]
        print(f"\nAvailable columns: {', '.join(columns)}")
        
        # Show sample data
        print("\nSample ecoregions:")
        cur.execute("""
            SELECT DISTINCT us_l3name 
            FROM ecoregions 
            WHERE us_l3name IS NOT NULL
            ORDER BY us_l3name
            LIMIT 10;
        """)
        for row in cur.fetchall():
            print(f"  - {row[0]}")
        
        cur.close()
        conn.close()
        
        print("\n✅ Ecoregion data loaded successfully!")
        print("   Ready to display in Streamlit app")
        
    except FileNotFoundError:
        print("❌ shp2pgsql not found. Install PostGIS tools:")
        print("   brew install postgis")
        sys.exit(1)
    except Exception as e:
        print(f"❌ Error: {e}")
        sys.exit(1)

if __name__ == "__main__":
    load_ecoregions()
