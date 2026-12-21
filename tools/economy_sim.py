"""Economy simulator. Reads balance targets and prints earn-rate vs price report.
Run: python tools/economy_sim.py
Numbers mirror src/ReplicatedStorage/Shared/Config/{Shops,Missions,Progression}.luau (kept in sync by hand; see PRICES/EARN below).
"""
EARN_PER_15MIN_MISSION = (1000, 1500)   # docs/ECONOMY.md target
SESSION_MINUTES_PER_HOUR = 50           # active time per hour (rest is menus/travel)
AMMO_AND_REPAIR_SINK_PER_MISSION = 220  # typical ammo + medkit + repair spend

PRICES = {  # item: (price, target hours of play to afford)
    "VG-7 Vanguard rifle": (600, 0.17),
    "Armor plates x5": (350, 0.1),
    "Wolfhound 4x4": (5200, 1.5),
    "Bastion APC": (17000, 5.0),
    "Kestrel helicopter": (24000, 7.0),
    "Titan MBT": (55000, 16.0),
}


def net_per_hour(mission_income):
    missions = SESSION_MINUTES_PER_HOUR / 15
    return missions * (mission_income - AMMO_AND_REPAIR_SINK_PER_MISSION)


def main():
    lo, hi = (net_per_hour(x) for x in EARN_PER_15MIN_MISSION)
    mid = (lo + hi) / 2
    print(f"Net credits/hour: low={lo:.0f} mid={mid:.0f} high={hi:.0f}\n")
    print(f"{'Item':32}{'Price':>9}{'Hours(mid)':>12}{'Target h':>10}  Status")
    bad = 0
    for item, (price, target) in PRICES.items():
        hours = price / mid
        ok = 0.5 * target <= hours <= 1.6 * target
        bad += 0 if ok else 1
        print(f"{item:32}{price:>9}{hours:>12.2f}{target:>10.2f}  {'OK' if ok else 'ADJUST'}")
    print(f"\n{bad} item(s) out of band." if bad else "\nAll items within target bands.")


if __name__ == "__main__":
    main()
