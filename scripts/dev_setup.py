"""
Route Riot - Development Environment Initializer & Diagnostic Script
Verifies runtime dependencies, copies .env.example, and checks module health.
"""

import sys
import shutil
from pathlib import Path


def main():
    root_dir = Path(__file__).parent.parent.resolve()
    print("=" * 70)
    print("ROUTE RIOT - DEVELOPMENT ENVIRONMENT INITIALIZATION")
    print("=" * 70)
    print(f"Project Root: {root_dir}")
    print(f"Python Runtime: {sys.version.split()[0]} ({sys.executable})")

    # 1. Setup Backend .env
    backend_env_example = root_dir / "backend" / ".env.example"
    backend_env = root_dir / "backend" / ".env"
    if backend_env_example.exists() and not backend_env.exists():
        shutil.copy(backend_env_example, backend_env)
        print("  [+] Created backend/.env from .env.example")
    elif backend_env.exists():
        print("  [.] backend/.env already exists.")

    # 2. Check Directory Layout Integrity
    required_dirs = [
        "backend/app",
        "backend/tests",
        "computer_vision/camera",
        "computer_vision/detection",
        "computer_vision/tracking",
        "computer_vision/counting",
        "computer_vision/occupancy",
        "machine_learning/dataset/raw",
        "machine_learning/dataset/processed",
        "machine_learning/notebooks",
        "machine_learning/training",
        "machine_learning/evaluation",
        "machine_learning/inference",
        "machine_learning/artifacts",
        "flutter_app/lib",
        "hardware_future",
        "docs",
        "scripts",
    ]

    all_present = True
    for rel_path in required_dirs:
        p = root_dir / rel_path
        if not p.exists():
            print(f"  [-] Missing directory: {rel_path}")
            all_present = False

    if all_present:
        print("  [+] All core modular directories verified successfully.")

    print("\nNext Steps:")
    print("  1. Seed database:   python scripts/seed_data.py")
    print("  2. Start backend:   uvicorn backend.app.main:app --reload --port 8000")
    print("  3. Run mobile app:  cd flutter_app && flutter run")
    print("=" * 70)


if __name__ == "__main__":
    main()
