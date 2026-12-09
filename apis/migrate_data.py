"""
Migration script to copy existing JSON files to API structure
This script copies files from lib/database/ to apis/database/{app_id}/
"""
import json
import shutil
from pathlib import Path
import sys


def migrate_data(source_dir: str, target_app_id: str):
    """
    Migrate JSON files from source directory to API database structure
    
    Args:
        source_dir: Path to source directory (e.g., '../lib/database')
        target_app_id: App ID to use for the migrated data
    """
    source_path = Path(source_dir)
    target_path = Path(__file__).parent / "database" / target_app_id
    
    if not source_path.exists():
        print(f"Error: Source directory '{source_dir}' does not exist")
        return False
    
    # Create target directory
    target_path.mkdir(parents=True, exist_ok=True)
    print(f"Target directory: {target_path}")
    
    # List of JSON files to migrate
    json_files = list(source_path.glob("*.json"))
    
    if not json_files:
        print(f"No JSON files found in '{source_dir}'")
        return False
    
    print(f"\nFound {len(json_files)} JSON files to migrate")
    print(f"Target app ID: {target_app_id}\n")
    
    migrated = 0
    skipped = 0
    
    for json_file in json_files:
        target_file = target_path / json_file.name
        
        try:
            # Validate JSON before copying
            with open(json_file, 'r', encoding='utf-8') as f:
                json.load(f)  # Validate JSON
            
            # Copy file
            shutil.copy2(json_file, target_file)
            print(f"✓ Migrated: {json_file.name}")
            migrated += 1
        except json.JSONDecodeError as e:
            print(f"✗ Skipped (invalid JSON): {json_file.name} - {e}")
            skipped += 1
        except Exception as e:
            print(f"✗ Error migrating {json_file.name}: {e}")
            skipped += 1
    
    print(f"\nMigration complete!")
    print(f"  Migrated: {migrated} files")
    print(f"  Skipped: {skipped} files")
    print(f"\nAPI endpoint: http://localhost:8000/{target_app_id}/<filename>")
    
    return True


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python migrate_data.py <app_id> [source_dir]")
        print("\nExample:")
        print("  python migrate_data.py pos_1234567890_abc123")
        print("  python migrate_data.py pos_1234567890_abc123 ../lib/database")
        sys.exit(1)
    
    app_id = sys.argv[1]
    source_dir = sys.argv[2] if len(sys.argv) > 2 else "../lib/database"
    
    print("=" * 60)
    print("POS System Data Migration Tool")
    print("=" * 60)
    print(f"Source: {source_dir}")
    print(f"App ID: {app_id}")
    print("=" * 60)
    
    success = migrate_data(source_dir, app_id)
    
    if success:
        print("\n✓ Migration successful!")
        print("\nNext steps:")
        print("1. Start the API server: python run.py")
        print("2. Configure your Flutter app:")
        print("   - Database Source Type: 'api'")
        print(f"   - API Base URL: 'http://localhost:8000'")
        print(f"   - App ID: '{app_id}'")
    else:
        print("\n✗ Migration failed!")
        sys.exit(1)
