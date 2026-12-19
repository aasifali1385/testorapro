"""
Adds the plans to Firestore (the "plans" collection). Run it on your own PC,
next to mojpay.py; it is not part of the website and must not go to Vercel's
api folder.

    python setup_plans.py           adds the plans below that are missing
    python setup_plans.py list      shows the plans that are in Firestore now

A plan that already exists is never changed here. After the first run, change
prices and offers in the Firebase console (Firestore -> plans).

It signs in to Firebase the same way mojpay.py does: the service account key
file (*firebase-adminsdk*.json) next to this file or in the folder above,
or the name given as FIREBASE_KEY_FILE in the .env file. Never paste the key
into a .py file.
"""

import json
import sys
from datetime import datetime

import mojpay

# One entry per plan; the key is the plan's ID, which the app sends as productId.
#   pricePaise     full price for one month (4900 = Rs 49)
#   rewardPercent  100 is the normal task reward, 200 doubles it
#   color          "#RRGGBB", for the plan's icon in the app
#   offerPercent   this much off the price until offerUntil
#   active         False hides the plan and stops new orders for it
PLANS = {
    "starter": {"name": "Starter", "pricePaise": 4900, "rewardPercent": 150,
                "color": "#1B8A5A", "offerPercent": 50,
                # Half price through 31 December 2026, India time.
                "offerUntil": datetime(2027, 1, 1, tzinfo=mojpay.PLAN_TZ), "active": True},
    "silver": {"name": "Silver", "pricePaise": 9900, "rewardPercent": 200,
               "color": "#5B7083", "active": True},
    "gold": {"name": "Gold", "pricePaise": 19900, "rewardPercent": 400,
             "color": "#B07A00", "active": True},
    "platinum": {"name": "Platinum", "pricePaise": 49900, "rewardPercent": 800,
                 "color": "#5B4B9A", "active": True},
}


def add_missing(db, plans: dict) -> dict:
    """Creates each plan that does not exist yet. Says what it did with each."""
    done = {}
    for plan_id, plan in plans.items():
        ref = db.collection(mojpay.PLANS).document(plan_id)
        if ref.get().exists:
            done[plan_id] = "already there, not changed"
        else:
            ref.set(plan)
            done[plan_id] = "added"
    return done


def list_plans(db) -> dict:
    return {snap.id: snap.to_dict() for snap in db.collection(mojpay.PLANS).stream()}


def main() -> None:
    mojpay.load_env()
    args = sys.argv[1:]
    try:
        db = mojpay.get_store().db
        if not args:
            result = add_missing(db, PLANS)
        elif args == ["list"]:
            result = list_plans(db)
        else:
            sys.exit(__doc__)
    except mojpay.Problem as p:
        sys.exit(f"{p.code}: {p}")
    print(json.dumps(result, indent=2, ensure_ascii=False, default=str))


if __name__ == "__main__":
    main()
