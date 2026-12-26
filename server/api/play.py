"""
Where the games report to. The app opens a game with a play code (from
wallet.py), and the game sends the code back:

  POST /api/play   {"code": "...", "installedAt": 1766650000000,
                    "goals": {"levels": 2}}
        installedAt   when the game was installed, in milliseconds since 1970
        goals         how much of each goal was done with this code, by goal ID

  Answers {"ok": true, "goal": {"id", "title", "value", "target", "done"}} with
  the goal that is open today, or "goal": null when there is none.

A code belongs to one player and one game, and works until midnight in India.
There is no sign-in here: the code says who is playing. docs/game-integration.md
is the guide for game developers.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import wallet  # noqa: E402
from mojpay import now_utc  # noqa: E402


class handler(wallet.handler):
    def _post(self):
        request = self._body()
        return 200, wallet.get_wallet().report(
            request.get("code"), request.get("installedAt"), request.get("goals"), now_utc())
