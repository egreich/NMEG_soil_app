#!/usr/bin/env python3
"""
Test authentication setup
"""

import yaml
from yaml.loader import SafeLoader
import streamlit_authenticator as stauth

def test_auth():
    print("Testing authentication setup...")
    print("-" * 60)
    
    # Load config
    try:
        with open('config.yaml') as file:
            config = yaml.load(file, Loader=SafeLoader)
        print("✓ Config file loaded successfully")
    except Exception as e:
        print(f"✗ Failed to load config: {e}")
        return False
    
    # Check structure
    try:
        assert 'credentials' in config
        assert 'usernames' in config['credentials']
        assert 'cookie' in config
        print("✓ Config structure is valid")
    except AssertionError:
        print("✗ Config structure is invalid")
        return False
    
    # List users
    users = list(config['credentials']['usernames'].keys())
    print(f"✓ Found {len(users)} user(s): {', '.join(users)}")
    
    # Test authenticator creation
    try:
        authenticator = stauth.Authenticate(
            config['credentials'],
            config['cookie']['name'],
            config['cookie']['key'],
            config['cookie']['expiry_days']
        )
        print("✓ Authenticator object created successfully")
    except Exception as e:
        print(f"✗ Failed to create authenticator: {e}")
        return False
    
    print("-" * 60)
    print("✓ Authentication setup is working correctly!")
    print("\nDemo credentials:")
    print("  Username: demo   | Password: demo123")
    print("  Username: admin  | Password: admin123")
    
    return True

if __name__ == "__main__":
    success = test_auth()
    exit(0 if success else 1)
