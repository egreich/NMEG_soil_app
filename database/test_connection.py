#!/usr/bin/env python3
"""
Quick database connection test and query tool for NMEG Soil Database
"""

import psycopg2
import sys

DB_CONFIG = {
    'dbname': 'nmeg_soil_db',
    'user': 'egreich',
    'password': '',
    'host': 'localhost',
    'port': '5432'
}

def main():
    try:
        # Connect to database
        conn = psycopg2.connect(**DB_CONFIG)
        cursor = conn.cursor()
        
        print("=" * 60)
        print("NMEG Soil Database - Quick Stats")
        print("=" * 60)
        
        # Get table counts
        queries = [
            ("Sites", "SELECT COUNT(*) FROM sites"),
            ("Samples", "SELECT COUNT(*) FROM samples"),
            ("Texture Records", "SELECT COUNT(*) FROM soil_texture"),
            ("WP4 Measurements", "SELECT COUNT(*) FROM soil_water_potential"),
        ]
        
        print("\nTable Counts:")
        for name, query in queries:
            cursor.execute(query)
            count = cursor.fetchone()[0]
            print(f"  {name:20} {count:>6}")
        
        # Get site list
        print("\nSites:")
        cursor.execute("""
            SELECT 
                site_code,
                COUNT(DISTINCT sample_id) as num_samples
            FROM samples
            GROUP BY site_code
            ORDER BY site_code
        """)
        for row in cursor.fetchall():
            print(f"  {row[0]:15} {row[1]:>3} samples")
        
        # Recent texture measurements
        print("\nSample Texture Statistics:")
        cursor.execute("""
            SELECT 
                ROUND(AVG(sand_pct)::numeric, 1) as avg_sand,
                ROUND(AVG(clay_pct)::numeric, 1) as avg_clay,
                ROUND(AVG(silt_pct)::numeric, 1) as avg_silt
            FROM soil_texture
        """)
        row = cursor.fetchone()
        print(f"  Average Sand: {row[0]}%")
        print(f"  Average Clay: {row[1]}%")
        print(f"  Average Silt: {row[2]}%")
        
        # Water characteristics
        print("\nSoil Water Characteristics:")
        cursor.execute("""
            SELECT 
                ROUND(AVG(field_capacity)::numeric, 3) as avg_fc,
                ROUND(AVG(wilting_point)::numeric, 3) as avg_wp,
                ROUND(AVG(drainage_rate_cm_hr)::numeric, 2) as avg_drainage
            FROM soil_texture
        """)
        row = cursor.fetchone()
        print(f"  Average Field Capacity: {row[0]} cm³/cm³")
        print(f"  Average Wilting Point:  {row[1]} cm³/cm³")
        print(f"  Average Drainage Rate:  {row[2]} cm/hr")
        
        print("\n" + "=" * 60)
        print("✓ Database connection successful!")
        print("=" * 60)
        
        cursor.close()
        conn.close()
        
    except Exception as e:
        print(f"\n✗ Error connecting to database: {e}")
        sys.exit(1)

if __name__ == "__main__":
    main()
