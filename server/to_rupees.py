"""
One-time change of the database from paise to whole rupees.

    python to_rupees.py          show what would change, change nothing
    python to_rupees.py apply    make the changes

It adds the rupee fields next to the old paise ones and removes nothing, so
the payment server that is live now keeps working until you redeploy mojpay.py:

    plans/{planId}         pricePaise 4900                -> price 49
    memberships/{userId}   paidPaise, earnLimitPaise      -> paid, earnLimit
                           (a paid amount with paise, like Rs 24.50, goes up
                           to the next rupee: 25)

Run it again any time; entries already changed are left alone.
"""

import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "api"))

import mojpay  # noqa: E402

CHANGES = {
    mojpay.PLANS: {"pricePaise": "price"},
    mojpay.MEMBERSHIPS: {"paidPaise": "paid", "earnLimitPaise": "earnLimit"},
}


def to_rupees(paise: int) -> int:
    """Whole rupees; half a rupee or more goes up."""
    return (paise + 50) // 100


def main() -> None:
    apply = sys.argv[1:] == ["apply"]
    mojpay.load_env()
    db = mojpay.get_store().db
    changed = 0
    for collection, fields in CHANGES.items():
        for doc in db.collection(collection).stream():
            data = doc.to_dict() or {}
            new = {rupee: to_rupees(data[paise]) for paise, rupee in fields.items()
                   if isinstance(data.get(paise), int) and rupee not in data}
            if not new:
                continue
            changed += 1
            print(f"{collection}/{doc.id}: {new}")
            if apply:
                doc.reference.update(new)
    if changed == 0:
        print("Nothing to change.")
    elif not apply:
        print(f"\n{changed} entries would change. Run: python to_rupees.py apply")
    else:
        print(f"\n{changed} entries changed.")


if __name__ == "__main__":
    main()
