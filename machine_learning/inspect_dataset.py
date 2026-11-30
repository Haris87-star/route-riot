"""
Route Riot - Dataset Inspection CLI
Entrypoint for Stage 1: Dataset Inspection
Usage:
    python -m machine_learning.inspect_dataset --path "path/to/bmtc.csv"
    python -m machine_learning.inspect_dataset
"""

import argparse
from pathlib import Path
import sys

from machine_learning.preprocessing.dataset_inspector import DatasetInspector
from machine_learning.config.settings import ARTIFACTS_DIR


def main():
    parser = argparse.ArgumentParser(description="Route Riot - Historical Transit Dataset Inspector")
    parser.add_argument(
        "--path", "-p",
        type=str,
        default=None,
        help="Path to CSV or Excel file (or directory containing BMTC datasets)"
    )
    parser.add_argument(
        "--output", "-o",
        type=str,
        default=None,
        help="Output Markdown report path (defaults to artifacts/inspection_report.md)"
    )
    parser.add_argument(
        "--max-rows", "-n",
        type=int,
        default=None,
        help="Maximum rows to read for rapid audit"
    )

    args = parser.parse_args()

    inspector = DatasetInspector(dataset_path=args.path)

    try:
        print("[*] Resolving dataset target...")
        resolved = inspector.resolve_dataset_file()
        print(f"[*] Found dataset: {resolved}")
        print("[*] Running comprehensive data audit...")
        results = inspector.inspect(resolved, max_rows=args.max_rows)
        report_md = inspector.generate_markdown_report()

        output_path = Path(args.output) if args.output else ARTIFACTS_DIR / "inspection_report.md"
        output_path.parent.mkdir(parents=True, exist_ok=True)
        with open(output_path, "w", encoding="utf-8") as f:
            f.write(report_md)

        print("\n" + "=" * 70)
        print("ROUTE RIOT - DATASET INSPECTION COMPLETE")
        print("=" * 70)
        print(f"File:         {results['filename']} ({results['filesize_mb']} MB)")
        print(f"Rows x Cols:  {results['dimensions']['rows']:,} rows × {results['dimensions']['columns']} columns")
        print(f"Date Range:   {results['date_range'].get('min_date')} to {results['date_range'].get('max_date')}")
        print(f"Unique Routes:{results['route_information'].get('unique_routes_count')}")
        print(f"Duplicates:   {results['duplicate_rows']['count']} ({results['duplicate_rows']['percentage']}%)")
        print(f"Report saved: {output_path}")
        print("=" * 70 + "\n")

    except Exception as e:
        print(f"\n[!] Dataset Inspection Error: {e}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
