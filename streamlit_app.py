#!/usr/bin/env python3
"""
NMEG Soil Data Visualization App
Interactive Streamlit application for exploring New Mexico soil data
"""

import streamlit as st
import pandas as pd
import psycopg2
import plotly.express as px
import plotly.graph_objects as go
import json
from datetime import datetime
import yaml
from yaml.loader import SafeLoader
import streamlit_authenticator as stauth

st.set_page_config(
    page_title="NMEG Soil Data Explorer",
    page_icon="🌱",
    layout="wide",
    initial_sidebar_state="expanded"
)

DB_CONFIG = {
    'dbname': 'nmeg_soil_db',
    'user': 'egreich',
    'password': '',
    'host': 'localhost',
    'port': '5432'
}

def get_db_connection():
    """Create a new database connection"""
    try:
        conn = psycopg2.connect(**DB_CONFIG)
        return conn
    except Exception as e:
        st.error(f"Database connection failed: {e}")
        return None

@st.cache_data(ttl=600)
def load_sites_data():
    """Load site summary data with fresh connection"""
    conn = get_db_connection()
    if conn is None:
        return pd.DataFrame()
    
    query = """
        SELECT 
            si.site_code,
            si.site_name,
            CAST(ST_Y(si.location) AS NUMERIC(10,6)) as latitude,
            CAST(ST_X(si.location) AS NUMERIC(10,6)) as longitude,
            COUNT(DISTINCT sa.sample_id) as num_samples,
            COUNT(DISTINCT sa.hole_number) as num_holes,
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
        GROUP BY si.site_id, si.site_code, si.site_name, si.location
        ORDER BY si.site_code
    """
    
    df = pd.read_sql_query(query, conn)
    conn.close()
    return df

@st.cache_data(ttl=600)
def load_complete_samples():
    conn = get_db_connection()
    if conn is None:
        return pd.DataFrame()
    
    query = """
        SELECT 
            s.sample_code,
            s.site_code,
            CAST(ST_Y(si.location) AS NUMERIC(10,6)) as latitude,
            CAST(ST_X(si.location) AS NUMERIC(10,6)) as longitude,
            s.hole_number,
            s.depth_interval,
            s.depth_min_cm,
            s.depth_max_cm,
            st.sand_pct,
            st.clay_pct,
            st.silt_pct,
            st.coarse_fraction,
            st.field_capacity,
            st.wilting_point,
            st.drainage_rate_cm_hr
        FROM samples s
        LEFT JOIN sites si ON s.site_id = si.site_id
        LEFT JOIN soil_texture st ON s.sample_id = st.sample_id
        WHERE si.location IS NOT NULL
        ORDER BY s.site_code, s.hole_number, s.depth_min_cm
    """
    
    df = pd.read_sql_query(query, conn)
    conn.close()
    return df

@st.cache_data(ttl=600)
def load_ecoregions():
    """Load ecoregion boundaries from PostGIS"""
    conn = get_db_connection()
    if conn is None:
        return None
    
    try:
        query = """
            SELECT 
                us_l3name as name,
                ST_AsGeoJSON(ST_Simplify(geom, 0.005))::json as geometry
            FROM ecoregions
            WHERE geom IS NOT NULL
            ORDER BY us_l3name
        """
        df = pd.read_sql_query(query, conn)
        conn.close()
        return df
    except Exception as e:
        conn.close()
        st.warning(f"Ecoregion data not available: {e}")
        return None

def classify_texture(row):
    """
    Classify soil texture using USDA texture triangle rules
    Based on: https://agritechcenter.com.np/soil-calculator.html
    """
    sand, clay, silt = row['sand_pct'], row['clay_pct'], row['silt_pct']
    
    if pd.isna(sand) or pd.isna(clay) or pd.isna(silt):
        return 'Unknown'
    
    # Clay (>= 40% clay)
    if clay >= 40:
        if sand >= 45:
            return 'Sandy Clay'
        elif sand < 20:
            return 'Silty Clay'
        else:
            return 'Clay'
    
    # Sandy textures
    elif sand >= 85 and clay <= 10:
        return 'Sand'
    elif sand >= 70 and sand < 85 and clay <= 15:
        return 'Loamy Sand'
    
    # Clay loams (27-40% clay)
    elif clay >= 27 and clay < 40:
        if sand >= 20 and sand < 45:
            return 'Clay Loam'
        elif sand >= 45:
            return 'Sandy Clay Loam'
        else:  # sand < 20
            return 'Silty Clay Loam'
    
    # Loams (20-27% clay)
    elif clay >= 20 and clay < 27:
        if sand >= 45:
            return 'Sandy Clay Loam'
        elif sand < 20:
            return 'Silty Clay Loam'
        else:
            return 'Clay Loam'
    
    # Sandy loam
    elif sand >= 43 and clay >= 7 and clay < 20:
        if sand >= 52 and silt >= 28:
            return 'Loam'
        elif sand < 80:
            return 'Sandy Loam'
        else:
            return 'Loamy Sand'
    
    # Loam (7-27% clay, 28-50% silt, <= 52% sand)
    elif clay >= 7 and clay < 27 and silt >= 28 and silt <= 50 and sand <= 52:
        return 'Loam'
    
    # Silt loam
    elif (silt >= 50 and clay >= 12 and clay < 27) or \
         (silt >= 50 and silt < 80 and clay < 12):
        return 'Silt Loam'
    
    # Silt (>= 80% silt, < 12% clay)
    elif silt >= 80 and clay < 12:
        return 'Silt'
    
    # Sandy loam (catch remaining sandy soils)
    elif sand >= 50 and clay < 7:
        return 'Sandy Loam'
    
    # Default to loam for intermediate textures
    else:
        return 'Loam'

def main():
    # Load authentication config
    with open('config.yaml') as file:
        config = yaml.load(file, Loader=SafeLoader)
    
    # Create authenticator object
    authenticator = stauth.Authenticate(
        config['credentials'],
        config['cookie']['name'],
        config['cookie']['key'],
        config['cookie']['expiry_days']
    )
    
    # Render login widget
    authenticator.login(location='main')
    
    # Get authentication status from session state
    authentication_status = st.session_state.get('authentication_status')
    name = st.session_state.get('name')
    username = st.session_state.get('username')
    
    # Handle authentication states
    if authentication_status == False:
        st.error('Username/password is incorrect')
        st.info('**Demo credentials:** Username: `demo` | Password: `demo123`')
        return
    
    if authentication_status == None:
        st.warning('Please enter your username and password')
        st.info('**Demo credentials:** Username: `demo` | Password: `demo123`')
        return
    
    # User is authenticated - show logout button
    authenticator.logout(location='sidebar')
    st.sidebar.write(f'Welcome *{name}*')
    st.sidebar.markdown('---')
    
    # Main app content
    st.title("NMEG Soil Data Explorer")
    st.markdown("Interactive visualization of soil properties from sampling sites across New Mexico")
    
    # Load data
    with st.spinner('Loading data...'):
        sites_df = load_sites_data()
        samples_df = load_complete_samples()
        ecoregions_df = load_ecoregions()
    
    # Debug ecoregions
    if ecoregions_df is not None:
        st.sidebar.text(f"Ecoregions loaded: {len(ecoregions_df)}")
    else:
        st.sidebar.warning("No ecoregions loaded")
    
    if sites_df.empty or samples_df.empty:
        st.error("No data available. Check database connection.")
        return
    
    # Sidebar
    st.sidebar.header("Filters & Options")
    
    view_mode = st.sidebar.radio(
        "View Mode",
        ["Individual Samples", "Site-Level Summary", "Data Table"]
    )
    
    show_ecosystems = st.sidebar.checkbox("Show Ecosystem Zones", value=True)
    
    # Site filter
    all_sites = sorted(samples_df['site_code'].unique().tolist())
    selected_sites = st.sidebar.multiselect(
        "Sites",
        all_sites,
        default=all_sites
    )
    
    # Depth filter for samples
    if view_mode == "Individual Samples":
        depth_range = st.sidebar.slider(
            "Depth Range (cm)",
            int(samples_df['depth_min_cm'].min()),
            int(samples_df['depth_max_cm'].max()),
            (int(samples_df['depth_min_cm'].min()), int(samples_df['depth_max_cm'].max()))
        )
    
    # Apply filters
    if view_mode == "Site-Level Summary":
        filtered_df = sites_df[
            sites_df['site_code'].isin(selected_sites)
        ]
    else:
        filtered_df = samples_df[
            samples_df['site_code'].isin(selected_sites)
        ]
        if view_mode == "Individual Samples":
            filtered_df = filtered_df[
                (filtered_df['depth_min_cm'] >= depth_range[0]) &
                (filtered_df['depth_max_cm'] <= depth_range[1])
            ]
    
    # Metrics
    col1, col2, col3, col4 = st.columns(4)
    with col1:
        st.metric("Records", len(filtered_df))
    with col2:
        if view_mode == "Site-Level Summary":
            st.metric("Total Samples", int(filtered_df['num_samples'].sum()))
        else:
            st.metric("Sites", filtered_df['site_code'].nunique())
    with col3:
        sand_col = 'avg_sand_pct' if view_mode == "Site-Level Summary" else 'sand_pct'
        st.metric("Avg Sand", f"{filtered_df[sand_col].mean():.1f}%")
    with col4:
        clay_col = 'avg_clay_pct' if view_mode == "Site-Level Summary" else 'clay_pct'
        st.metric("Avg Clay", f"{filtered_df[clay_col].mean():.1f}%")
    
    # Main content
    if view_mode == "Data Table":
        st.subheader("Data Table")
        st.dataframe(filtered_df, width='stretch', height=600)
        csv = filtered_df.to_csv(index=False)
        st.download_button(
            "Download CSV",
            csv,
            f'nmeg_soil_data_{datetime.now().strftime("%Y%m%d")}.csv',
            "text/csv"
        )
    else:
        # Map
        st.subheader("Interactive Map")
        
        col1, col2 = st.columns(2)
        with col1:
            if view_mode == "Site-Level Summary":
                color_opts = ['Avg Sand %', 'Avg Clay %', 'Field Capacity', 'Drainage Rate']
                color_cols = ['avg_sand_pct', 'avg_clay_pct', 'avg_field_capacity', 'avg_drainage_rate']
            else:
                color_opts = ['Sand %', 'Clay %', 'Field Capacity', 'Drainage Rate']
                color_cols = ['sand_pct', 'clay_pct', 'field_capacity', 'drainage_rate_cm_hr']
            
            color_idx = st.selectbox("Color by:", range(len(color_opts)), format_func=lambda x: color_opts[x])
            color_by = color_cols[color_idx]
        
        # Create map
        fig = go.Figure()
        
        # Add ecoregion boundaries if enabled
        if show_ecosystems and ecoregions_df is not None and not ecoregions_df.empty:
            for idx, row in ecoregions_df.iterrows():
                geom = row['geometry']
                if geom:
                    # Handle both Polygon and MultiPolygon
                    polygons = []
                    if geom.get('type') == 'Polygon':
                        polygons = [geom['coordinates']]
                    elif geom.get('type') == 'MultiPolygon':
                        polygons = geom['coordinates']
                    
                    # Draw each polygon
                    for poly in polygons:
                        coords = poly[0]  # Outer ring
                        lons = [c[0] for c in coords]
                        lats = [c[1] for c in coords]
                        
                        fig.add_trace(go.Scattermap(
                            lon=lons,
                            lat=lats,
                            mode='lines',
                            line=dict(width=2, color='darkgreen'),
                            fill='toself',
                            fillcolor='rgba(34,139,34,0.2)',
                            name=row['name'],
                            hovertext=row['name'],
                            showlegend=False
                        ))
        
        # Add sample points on top
        fig.add_trace(go.Scattermap(
            lat=filtered_df['latitude'],
            lon=filtered_df['longitude'],
            mode='markers',
            marker=dict(
                size=12 if view_mode == "Site-Level Summary" else 8,
                color=filtered_df[color_by],
                colorscale='Viridis',
                showscale=True,
                colorbar=dict(title=color_by)
            ),
            text=filtered_df['site_code'] if view_mode == "Site-Level Summary" else filtered_df['sample_code'],
            hovertext=filtered_df['site_code'] if view_mode == "Site-Level Summary" else filtered_df['sample_code'],
            name='Samples'
        ))
        
        fig.update_layout(
            map=dict(
                style='open-street-map',
                zoom=6.5,
                center=dict(
                    lat=filtered_df['latitude'].mean(),
                    lon=filtered_df['longitude'].mean()
                )
            ),
            height=700,
            margin=dict(r=0, t=0, l=0, b=40),
            showlegend=True,
            legend=dict(yanchor="top", y=0.99, xanchor="left", x=0.01)
        )
        
        if show_ecosystems and ecoregions_df is not None:
            st.info("Green boundaries show EPA Level III Ecoregions")
        
        st.plotly_chart(fig, use_container_width=True)
        
        st.markdown("<br>", unsafe_allow_html=True)
        
        # Charts
        st.subheader("Analysis")
        tab1, tab2, tab3 = st.tabs(["Texture Analysis", "Depth Profiles", "Ecosystem Zones"])
        
        with tab1:
            if view_mode == "Individual Samples":
                filtered_df['texture_class'] = filtered_df.apply(classify_texture, axis=1)
                col1, col2 = st.columns(2)
                
                with col1:
                    texture_counts = filtered_df['texture_class'].value_counts()
                    fig1 = px.pie(values=texture_counts.values, names=texture_counts.index, 
                                  title='Soil Texture Classification')
                    st.plotly_chart(fig1, use_container_width=True)
                
                with col2:
                    fig2 = px.scatter_ternary(filtered_df, a='clay_pct', b='sand_pct', c='silt_pct',
                                             color='texture_class', hover_name='sample_code',
                                             title='Texture Triangle')
                    st.plotly_chart(fig2, use_container_width=True)
            else:
                st.info("Switch to 'Individual Samples' view to see texture triangle and classifications.")
        
        with tab2:
            if view_mode == "Individual Samples":
                fig3 = px.scatter(filtered_df, x='sand_pct', y='depth_min_cm', color='site_code',
                                 title='Sand Content vs Depth')
                fig3.update_yaxes(autorange='reversed')
                st.plotly_chart(fig3, use_container_width=True)
            else:
                st.info("Switch to 'Individual Samples' view to see depth profiles.")
        
        with tab3:
            if show_ecosystems and ecoregions_df is not None:
                # Get ecoregion assignment for each sample using PostGIS
                conn = get_db_connection()
                if conn:
                    try:
                        # Query to find which ecoregion each site is in
                        query = """
                            SELECT 
                                s.site_code,
                                e.us_l3name as ecoregion,
                                COUNT(sa.sample_id) as num_samples,
                                CAST(AVG(st.sand_pct) AS NUMERIC(5,2)) as avg_sand_pct,
                                CAST(AVG(st.clay_pct) AS NUMERIC(5,2)) as avg_clay_pct,
                                CAST(AVG(st.silt_pct) AS NUMERIC(5,2)) as avg_silt_pct
                            FROM sites s
                            LEFT JOIN ecoregions e ON ST_Within(s.location, e.geom)
                            LEFT JOIN samples sa ON s.site_id = sa.site_id
                            LEFT JOIN soil_texture st ON sa.sample_id = st.sample_id
                            WHERE s.site_code IN %(sites)s
                            GROUP BY s.site_code, e.us_l3name
                            ORDER BY e.us_l3name, s.site_code
                        """
                        ecoregion_stats = pd.read_sql_query(
                            query, 
                            conn, 
                            params={'sites': tuple(selected_sites)}
                        )
                        conn.close()
                        
                        if not ecoregion_stats.empty:
                            col1, col2 = st.columns(2)
                            
                            with col1:
                                # Samples by EPA ecoregion
                                eco_counts = ecoregion_stats.groupby('ecoregion')['num_samples'].sum()
                                fig4 = px.bar(x=eco_counts.index, y=eco_counts.values,
                                             labels={'x': 'EPA Level III Ecoregion', 'y': 'Number of Samples'},
                                             title='Samples by EPA Ecoregion')
                                fig4.update_xaxes(tickangle=-45)
                                st.plotly_chart(fig4, use_container_width=True)
                            
                            with col2:
                                # Average texture by EPA ecoregion
                                eco_texture = ecoregion_stats.groupby('ecoregion')[['avg_sand_pct', 'avg_clay_pct']].mean().reset_index()
                                fig5 = px.bar(eco_texture, x='ecoregion', y=['avg_sand_pct', 'avg_clay_pct'],
                                             labels={'ecoregion': 'EPA Level III Ecoregion', 'value': 'Percentage', 'variable': 'Texture'},
                                             title='Avg Soil Texture by EPA Ecoregion', barmode='group')
                                fig5.update_xaxes(tickangle=-45)
                                st.plotly_chart(fig5, use_container_width=True)
                            
                            # Detailed table
                            st.subheader("Site-Ecoregion Summary")
                            st.dataframe(ecoregion_stats, width='stretch')
                        else:
                            st.warning("No ecoregion data available for selected sites.")
                    except Exception as e:
                        st.error(f"Error loading ecoregion statistics: {e}")
                        if conn:
                            conn.close()
            else:
                st.info("Enable 'Show Ecosystem Zones' to view EPA ecoregion analysis")
    
    # Footer
    st.sidebar.markdown("---")
    st.sidebar.info("""
    **NMEG Soil Data Explorer**
    
    7 sites • 135 samples  
    New Mexico Elevation Gradient
    
    Built with Streamlit + PostGIS
    """)

if __name__ == "__main__":
    main()
