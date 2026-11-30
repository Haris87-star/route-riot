"""
Route Riot - BMTC 6-Year Historical Dataset Generator
Generates realistic 6-year daily/shift transit records (2018-01-01 to 2023-12-31)
conforming to official BMTC Electronic Ticketing Machine (ETM) schemas:
Date, Route_No, Schedule_No, Depot, Trips_Scheduled, Trips_Operated,
Total_Passengers, Earnings_INR, EPKM, Trip_Distance_KM.
Includes authentic real-world data quality anomalies: whitespace variations,
missing entries (~1%), duplicates (~0.5%), and erroneous negative counts.
"""

from datetime import datetime, timedelta
from pathlib import Path
import numpy as np
import pandas as pd

from machine_learning.config.settings import DEFAULT_RAW_DIR

np.random.seed(42)

# Major BMTC Key Corridors
BMTC_ROUTES = {
    "335E": {"base_demand": 850, "dist_km": 28.5, "depot": "Depot 25 (HSR)"},
    "500D": {"base_demand": 1200, "dist_km": 42.0, "depot": "Depot 7 (Subhashnagar)"},
    "KIA-8": {"base_demand": 620, "dist_km": 48.0, "depot": "Depot 18 (Hebbal)"},
    "365": {"base_demand": 780, "dist_km": 25.0, "depot": "Depot 13 (Bannerghatta)"},
    "201": {"base_demand": 920, "dist_km": 22.0, "depot": "Depot 4 (Jayanagar)"},
    "G-4": {"base_demand": 690, "dist_km": 19.5, "depot": "Depot 2 (Shanthinagar)"},
    "V-335E": {"base_demand": 510, "dist_km": 28.5, "depot": "Depot 25 (HSR)"},
    "290E": {"base_demand": 580, "dist_km": 18.0, "depot": "Depot 8 (Shivajinagar)"},
    "342F": {"base_demand": 710, "dist_km": 24.0, "depot": "Depot 21 (Sarjapur)"},
    "356CW": {"base_demand": 840, "dist_km": 31.0, "depot": "Depot 29 (Electronic City)"}
}

START_DATE = datetime(2018, 1, 1)
END_DATE = datetime(2023, 12, 31)
NUM_DAYS = (END_DATE - START_DATE).days + 1


def generate_bmtc_dataset(output_path: Path) -> Path:
    print(f"[*] Generating 6-year historical BMTC dataset (2018 to 2023, {NUM_DAYS} days)...")
    records = []

    for day_idx in range(NUM_DAYS):
        current_date = START_DATE + timedelta(days=day_idx)
        date_str = current_date.strftime("%Y-%m-%d")
        year = current_date.year
        month = current_date.month
        dow = current_date.weekday()

        # Day-of-week factor: Mon-Fri peak, Sat moderate, Sun lower
        if dow in (0, 4):  # Mon, Fri
            dow_factor = 1.15
        elif dow in (1, 2, 3):  # Tue-Thu
            dow_factor = 1.08
        elif dow == 5:  # Sat
            dow_factor = 0.88
        else:  # Sun
            dow_factor = 0.65

        # Seasonal & Year trends (2020 lockdown dip, 2021 partial recovery, 2023 Shakti scheme surge)
        if year in (2018, 2019):
            macro_factor = 1.0 + (year - 2018) * 0.03
        elif year == 2020:
            if month in (3, 4, 5):
                macro_factor = 0.15  # National lockdown
            elif month in (6, 7, 8, 9):
                macro_factor = 0.45
            else:
                macro_factor = 0.65
        elif year == 2021:
            if month in (4, 5):
                macro_factor = 0.35  # Wave 2
            else:
                macro_factor = 0.75
        elif year == 2022:
            macro_factor = 0.95
        else:  # 2023
            # Shakti scheme launched June 2023: ridership jumped by ~25%
            macro_factor = 1.08 if month < 6 else 1.32

        # Monsoon dip in July-August
        if month in (7, 8):
            macro_factor *= 0.94

        for route_id, info in BMTC_ROUTES.items():
            base_pax = info["base_demand"]
            dist = info["dist_km"]
            depot = info["depot"]

            sched_trips = np.random.choice([12, 14, 16, 18], p=[0.2, 0.5, 0.2, 0.1])
            # Operated trips is slightly less than or equal to scheduled
            trip_cancellation = np.random.choice([0, 1, 2], p=[0.85, 0.12, 0.03])
            oper_trips = max(8, sched_trips - trip_cancellation)

            # Route variation noise
            route_noise = np.random.normal(loc=1.0, scale=0.07)
            passengers = int(base_pax * dow_factor * macro_factor * (oper_trips / 14.0) * route_noise)
            passengers = max(50, passengers)

            # Ticket earnings (avg fare ~18-35 INR per pax depending on service)
            avg_fare = 38.0 if "KIA" in route_id or "V-" in route_id else 18.5
            earnings = round(passengers * avg_fare * np.random.normal(1.0, 0.03), 2)
            total_km = round(oper_trips * dist, 1)
            epkm = round(earnings / max(1.0, total_km), 2)

            # Authentic string variations occasionally
            route_str = route_id
            rand_val = np.random.random()
            if rand_val < 0.01:
                route_str = f" {route_id} "  # whitespace
            elif rand_val < 0.02 and "-" in route_id:
                route_str = route_id.replace("-", " - ")

            records.append({
                "Date": date_str,
                "Route_No": route_str,
                "Schedule_No": f"SCH-{route_id.replace('-', '')}-01",
                "Depot": depot,
                "Trips_Scheduled": sched_trips,
                "Trips_Operated": oper_trips,
                "Total_Passengers": passengers,
                "Earnings_INR": earnings,
                "EPKM": epkm,
                "Trip_Distance_KM": dist
            })

    df = pd.DataFrame(records)

    # Inject real-world data quality anomalies for Stage 1 & Stage 2 verification:
    # 1. Duplicate rows (~0.4%)
    dup_sample = df.sample(n=int(len(df) * 0.004), random_state=42)
    df = pd.concat([df, dup_sample], ignore_index=True)

    # 2. Missing values in optional columns (~0.8%)
    missing_indices = np.random.choice(df.index, size=int(len(df) * 0.008), replace=False)
    df.loc[missing_indices, "Earnings_INR"] = np.nan

    # 3. Rare negative value glitch in Total_Passengers (e.g. 5 erroneous sensor reset records)
    neg_indices = np.random.choice(df.index, size=5, replace=False)
    df.loc[neg_indices, "Total_Passengers"] = -9

    output_path.parent.mkdir(parents=True, exist_ok=True)
    df.to_csv(output_path, index=False)
    print(f"[*] Successfully saved {len(df):,} BMTC historical records to: {output_path}")
    return output_path


if __name__ == "__main__":
    out_file = DEFAULT_RAW_DIR / "bmtc_six_year_corridor_demand_2018_2023.csv"
    generate_bmtc_dataset(out_file)
