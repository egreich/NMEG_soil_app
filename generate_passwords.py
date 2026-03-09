#!/usr/bin/env python3
"""
Generate hashed passwords for Streamlit authentication
"""

import bcrypt

def generate_hash(password):
    """Generate a bcrypt hash for a password"""
    return bcrypt.hashpw(password.encode(), bcrypt.gensalt()).decode()

if __name__ == "__main__":
    print("Password Hasher for NMEG Soil Data App\n")
    print("This tool generates hashed passwords for user authentication.")
    print("-" * 60)
    
    # Generate hashes
    passwords = []
    
    while True:
        password = input("\nEnter password to hash (or press Enter to finish): ")
        if not password:
            break
        passwords.append(password)
    
    if passwords:
        print("\n" + "=" * 60)
        print("HASHED PASSWORDS")
        print("=" * 60)
        for i, password in enumerate(passwords, 1):
            hashed = generate_hash(password)
            print(f"\n{i}. {hashed}")
        print("\n" + "=" * 60)
        print("\nCopy these hashed passwords to your config.yaml file")
    else:
        print("\nNo passwords entered.")
    
    # Example configuration
    print("\n" + "=" * 60)
    print("EXAMPLE CONFIG.YAML FORMAT")
    print("=" * 60)
    print("""
credentials:
  usernames:
    jsmith:
      email: john.smith@example.com
      name: John Smith
      password: $2b$12$...  # Use generated hash here
    jdoe:
      email: jane.doe@example.com
      name: Jane Doe
      password: $2b$12$...  # Use generated hash here
cookie:
  expiry_days: 30
  key: nmeg_soil_auth_key  # Change this to a random string
  name: nmeg_soil_cookie
preauthorized:
  emails:
  - melsby@example.com
""")
