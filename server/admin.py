"""
Jobs you run on your own PC. They use the real Firestore, through the
*firebase-adminsdk*.json key file in this folder.

    python admin.py seed                 Puts the plans and games of seed.json in
                                         Firestore. Entries that already exist are
                                         left alone, so your own changes are kept.
    python admin.py seed --overwrite     The same, but replaces existing entries.

    python admin.py withdrawals          The withdrawal requests waiting to be paid,
                                         and which players keep reinstalling games.
    python admin.py paid <id>            You sent the money: marks the request paid.
    python admin.py reject <id> [why]    Refuses the request and puts the money back
                                         in the player's wallet.

    python admin.py progress <userId> <gameId> <goalId> <value>
                                         Sets how far a player is in a goal, for
                                         tests and corrections. The games report it
                                         themselves (api/play.py).
"""

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "api"))

import mojpay  # noqa: E402
import wallet  # noqa: E402


def seed(db, overwrite: bool) -> None:
    with open(os.path.join(HERE, "seed.json"), encoding="utf-8") as f:
        data = json.load(f)
    for plan in data["plans"].values():
        plan["offerUntil"] = mojpay._when(plan.get("offerUntil"))
    for collection in (mojpay.PLANS, wallet.GAMES):
        for doc_id, entry in data[collection].items():
            ref = db.collection(collection).document(doc_id)
            if ref.get().exists and not overwrite:
                print(f"kept     {collection}/{doc_id}")
                continue
            ref.set(entry)
            print(f"written  {collection}/{doc_id}")


def withdrawals(db) -> None:
    from google.cloud.firestore_v1.base_query import FieldFilter
    waiting = sorted(
        ((snap.id, snap.to_dict()) for snap in db.collection(wallet.WITHDRAWALS)
         .where(filter=FieldFilter("status", "==", "pending")).stream()),
        key=lambda item: item[1]["createdAt"])
    for doc_id, w in waiting:
        when = w["createdAt"].astimezone(mojpay.PLAN_TZ).strftime("%d %b %H:%M")
        print(f"{doc_id}  Rs {w['amount']:>5}  {w['upiId']:<30}  {when}  user {w['userId']}")
        for played in db.collection(wallet.USERS).document(w["userId"]) \
                .collection("games").stream():
            again = wallet.recent_reinstalls(played.to_dict().get("installs"), mojpay.now_utc())
            if again >= wallet.REINSTALLS_TO_CHECK:
                print(f"    check first: installed {played.id} again {again} times in 30 days")
    print(f"{len(waiting)} waiting, Rs {sum(w['amount'] for _, w in waiting)} in all")


def progress(db, user_id: str, game_id: str, goal_id: str, value: str) -> None:
    db.collection(wallet.USERS).document(user_id).collection("goals") \
        .document(wallet.goal_doc_id(game_id, goal_id)) \
        .set({"gameId": game_id, "goalId": goal_id, "value": int(value)}, merge=True)
    print("saved")


def main() -> None:
    mojpay.load_env()
    args = sys.argv[1:]
    try:
        db = mojpay.get_store().db
        if args[:1] == ["seed"] and args[1:] in ([], ["--overwrite"]):
            seed(db, overwrite=len(args) == 2)
        elif args == ["withdrawals"]:
            withdrawals(db)
        elif args[:1] == ["paid"] and len(args) == 2:
            done = wallet.Wallet(db).settle(args[1], True, mojpay.now_utc())
            print(f"paid: Rs {done['amount']} to {done['upiId']}")
        elif args[:1] == ["reject"] and len(args) >= 2:
            done = wallet.Wallet(db).settle(args[1], False, mojpay.now_utc(), " ".join(args[2:]))
            print(f"rejected: Rs {done['amount']} is back in the wallet of {done['userId']}")
        elif args[:1] == ["progress"] and len(args) == 5:
            progress(db, *args[1:])
        else:
            sys.exit(__doc__)
    except mojpay.Problem as p:
        sys.exit(f"{p.code}: {p}")


if __name__ == "__main__":
    main()
