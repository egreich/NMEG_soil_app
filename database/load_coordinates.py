#!/usr/bin/env python3
"""
Load site coordinates from CSV into PostgreSQL database
Updates the sites table with geographic coordinates (PostGIS geometry)
"""

import pandas as pd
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

def main():
    print("=" * 60)
    print("Loading Site Coordinates into Database")
    print("=" * 60)
    
    # Load CSV file
    csv_file = Path(__file__).parent.parent / 'site_locations.csv'
    
    if not csv_file.exists():
        print(f"✗ Error: File not found: {csv_file}")
        sys.exit(1)
    
    df = pd.read_csv(csv_file)
    print(f"\n✓ Loaded {len(df)} site locations from CSV")
    print(df.to_string(index=False))
    
    # Connect to database
    try:
        conn = psycopg2.connect(**DB_CONFIG)
        cursor = conn.cursor()
        print("\n✓ Connected to database")
    except Exception as e:
        print(f"\n✗ Error connecting to database: {e}")
        sys.exit(1)
    
    # Update sites with coordinates
    print("\nUpdating site coordinates...")
    updated_count = 0
    not_found = []
    
    for _, row in df.iterrows():
        site_code = row['sitename']
        lat = row['lat']
        lon = row['lon']
        
        # Update site with PostGIS geometry point (SRID 4326 = WGS84)
        cursor.execute("""
            UPDATE sites 
            SET location = ST_SetSRID(ST_MakePoint(%s, %s), 4326),
                updated_at = CURRENT_TIMESTAMP
            WHERE site_code = %s
            RETURNING site_id, site_code
        """, (lon, lat, site_code))
        
        result = cursor.fetchone()
        if result:
            print(f"  ✓ {site_code:12} → ({lat:.6f}, {lon:.6f})")
            updated_count += 1
        else:
            print(f"  ⚠ {site_code:12} not found in database")
            not_found.append(site_code)
    
    conn.commit()
    
    # Verify updates
    print("\n" + "=" * 60)
    print("Verification")
    print("=" * 60)
    
    cursor.execute("""
        SELECT 
            site_code,
            ST_Y(location) as latitude,
            ST_X(location) as longitude,
            location IS NOT NULL as has_location
        FROM sites
        ORDER BY site_code
    """)
    
    print(f"\n{'Site Code':<15} {'Latitude':<12} {'Longitude':<12} {'Status'}")
    print("-" * 55)
    for row in cursor.fetchall():
        site_code, lat, lon, has_location = row
        if has_location:
            print(f"{site_code:<15} {lat:<12.6f} {lon:<12.6f} ✓")
        else:
            print(f"{site_code:<15} {'N/A':<12} {'N/A':<12} ✗")
    
    # Summary
    print("\n" + "=" * 60)
    print(f"✓ Successfully updated {updated_count} sites with coordinates")
    if not_found:
        print(f"⚠ Sites not found in database: {', '.join(not_found)}")
    print("=" * 60)
    
    # Test spatial query
    print("\nTesting spatial queries...")
    
    # Calculate distances between all site pairs
    cursor.execute("""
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
            AND a.location IS NOT NULL
            AND b.location IS NOT NULL
        ORDER BY distance_km
        LIMIT 5
    """)
    
    print("\nClosest site pairs:")
    for row in cursor.fetchall():
        print(f"  {row[0]} ↔ {row[1]}: {row[2]} km")
    
    # Centroid of all sites
    cursor.execute("""
        SELECT 
            ST_Y(ST_Centroid(ST_Collect(location))) as center_lat,
            ST_X(ST_Centroid(ST_Collect(location))) as center_lon
        FROM sites
        WHERE location IS NOT NULL
    """)
    
    result = cursor.fetchone()
    if result:
        print(f"\nGeographic center of all sites: ({result[0]:.6f}, {result[1]:.6f})")
    
    cursor.close()
    conn.close()
    print("\n✓ Database connection closed")

if __name__ == "__main__":
    main()
