#!/bin/bash
# Quick start script for NMEG Soil Data Streamlit App

echo "🌱 Starting NMEG Soil Data Explorer..."
echo "================================================"

# Check if PostgreSQL is running
if ! pgrep -x postgres > /dev/null; then
    echo "⚠️  PostgreSQL is not running. Starting it..."
    brew services start postgresql@17
    sleep 2
fi

# Activate virtual environment and run Streamlit
cd '/Users/egreich/Desktop/employment/soil health institute/NMEG_soil_analysis'

# Run streamlit
"/Users/egreich/Desktop/employment/soil health institute/NMEG_soil_analysis/.venv/bin/python" -m streamlit run streamlit_app.py

echo "================================================"
echo "App should open in your browser automatically"
echo "If not, visit: http://localhost:8501"
echo ""
echo "To stop the app, press Ctrl+C"
