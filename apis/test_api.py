"""
Simple test script to verify API endpoints
"""
import requests
import json
import sys

BASE_URL = "http://localhost:8000"
APP_ID = "pos_test_1234567890"  # Change this to your app ID


def test_health():
    """Test health check endpoint"""
    print("Testing health check...")
    try:
        response = requests.get(f"{BASE_URL}/health")
        print(f"  Status: {response.status_code}")
        print(f"  Response: {response.json()}")
        return response.status_code == 200
    except Exception as e:
        print(f"  Error: {e}")
        return False


def test_get_file(filename: str):
    """Test GET endpoint"""
    print(f"\nTesting GET /{APP_ID}/{filename}...")
    try:
        response = requests.get(f"{BASE_URL}/{APP_ID}/{filename}")
        print(f"  Status: {response.status_code}")
        if response.status_code == 200:
            data = response.json()
            if isinstance(data, list):
                print(f"  Response: Array with {len(data)} items")
            else:
                print(f"  Response: Object")
            return True
        else:
            print(f"  Response: {response.text}")
            return False
    except Exception as e:
        print(f"  Error: {e}")
        return False


def test_save_file(filename: str, data):
    """Test POST/PUT endpoint"""
    print(f"\nTesting POST /{APP_ID}/{filename}...")
    try:
        response = requests.post(
            f"{BASE_URL}/{APP_ID}/{filename}",
            json=data,
            headers={"Content-Type": "application/json"}
        )
        print(f"  Status: {response.status_code}")
        print(f"  Response: {response.json()}")
        return response.status_code in [200, 201]
    except Exception as e:
        print(f"  Error: {e}")
        return False


def main():
    print("=" * 60)
    print("POS System API Test")
    print("=" * 60)
    print(f"Base URL: {BASE_URL}")
    print(f"App ID: {APP_ID}")
    print("=" * 60)
    
    # Test health check
    if not test_health():
        print("\n✗ Health check failed. Is the server running?")
        print("  Start server with: python run.py")
        sys.exit(1)
    
    # Test getting a file
    test_get_file("users.json")
    
    # Test saving a file
    test_data = [
        {"id": "test_user_1", "name": "Test User", "email": "test@example.com"}
    ]
    test_save_file("test_users.json", test_data)
    
    # Verify the saved file
    test_get_file("test_users.json")
    
    print("\n" + "=" * 60)
    print("Test complete!")
    print("=" * 60)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("\n\nTest interrupted by user")
        sys.exit(0)
