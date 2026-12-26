"""
Tests for api/wallet.py against the Firestore emulator (never the real
database):

    firebase emulators:exec --only firestore --project demo-testora "python server/test_wallet.py"
"""

import json
import os
import sys
import unittest
from datetime import datetime, timedelta

if not os.environ.get("FIRESTORE_EMULATOR_HOST"):
    sys.exit(__doc__)

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "api"))

from google.auth.credentials import AnonymousCredentials  # noqa: E402
from google.cloud import firestore  # noqa: E402

import wallet  # noqa: E402
from mojpay import PLAN_TZ, Problem  # noqa: E402

GAME = {
    "name": "Dragon Keep", "active": True,
    "goals": [
        {"id": "play", "kind": "playTime", "title": "Play 5 minutes", "reward": 3, "target": 5},
        {"id": "levels", "kind": "levels", "title": "Clear 3 levels", "reward": 5, "target": 3},
        {"id": "big", "kind": "collect", "title": "Big one", "reward": 60, "target": 1},
    ],
}
DAY1 = datetime(2026, 12, 10, 12, 0, tzinfo=PLAN_TZ)


class WalletTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.db = firestore.Client(project="demo-testora", credentials=AnonymousCredentials())
        cls.w = wallet.Wallet(cls.db)
        cls.run_no = 0

    def setUp(self):
        # Fresh users and codes for every test, so tests don't meet each other.
        type(self).run_no += 1
        tag = f"{os.getpid()}-{self.run_no}"
        self.a, self.b = f"a-{tag}", f"b-{tag}"
        self.db.collection("games").document("dragon").set(GAME)

    def user(self, uid):
        return self.db.collection("users").document(uid).get().to_dict()

    def entries(self, uid):
        return {s.id: s.to_dict() for s in
                self.db.collection("users").document(uid).collection("transactions").stream()}

    def progress(self, uid, goal, **fields):
        self.db.collection("users").document(uid).collection("goals") \
            .document(f"dragon__{goal}") \
            .set({"gameId": "dragon", "goalId": goal, **fields}, merge=True)

    def code(self, problem_code, call):
        with self.assertRaises(Problem) as raised:
            call()
        self.assertEqual(raised.exception.code, problem_code)

    def test_signin_makes_a_profile_once(self):
        first = self.w.signin(self.a, "Asha Rao", DAY1)["profile"]
        again = self.w.signin(self.a, "Someone Else", DAY1 + timedelta(days=1))["profile"]
        self.assertRegex(first["myCode"], wallet.CODE)
        self.assertEqual(again["myCode"], first["myCode"])
        self.assertEqual(self.user(self.a)["name"], "Asha")
        self.assertEqual(self.user(self.a)["balance"], 0)
        owner = self.db.collection("referralCodes").document(first["myCode"]).get().to_dict()
        self.assertEqual(owner["userId"], self.a)

    def test_actions_need_a_profile(self):
        self.code("no_profile", lambda: self.w.checkin(self.a, DAY1))

    def test_checkin_once_a_day_with_a_streak(self):
        self.w.signin(self.a, "A", DAY1)
        paid = [self.w.checkin(self.a, DAY1 + timedelta(days=d))["transactions"][0]["amount"]
                for d in range(8)]
        self.assertEqual(paid, [1, 1, 1, 1, 2, 2, 3, 1])
        self.code("already_checked_in",
                  lambda: self.w.checkin(self.a, DAY1 + timedelta(days=7, hours=3)))
        self.assertEqual(self.user(self.a)["balance"], 12)
        # A missed day starts the streak again.
        late = self.w.checkin(self.a, DAY1 + timedelta(days=9))
        self.assertEqual(late["profile"]["checkInStreak"], 1)

    def test_claim_follows_the_rules(self):
        self.w.signin(self.a, "A", DAY1)
        claim = lambda goal, when=DAY1: self.w.claim(self.a, "dragon", goal, when)  # noqa: E731
        self.code("unknown_goal", lambda: claim("nope"))
        self.code("not_open", lambda: claim("levels"))
        self.progress(self.a, "play", started=True, value=4)
        self.code("not_completed", lambda: claim("play"))
        self.progress(self.a, "play", value=5)

        done = claim("play")
        self.assertEqual(done["transactions"][0]["amount"], 3)
        self.assertEqual(done["transactions"][0]["subtitle"], "Dragon Keep")
        self.assertEqual(self.user(self.a)["balance"], 3)
        self.code("already_claimed", lambda: claim("play"))

        self.progress(self.a, "levels", value=3)
        self.code("tomorrow", lambda: claim("levels"))
        self.assertEqual(claim("levels", DAY1 + timedelta(days=1))["profile"]["balance"], 8)

    def test_the_answers_can_be_sent_as_json(self):
        json.dumps(self.w.signin(self.a, "A", DAY1))
        json.dumps(self.w.checkin(self.a, DAY1))
        self.progress(self.a, "play", value=5)
        json.dumps(self.w.claim(self.a, "dragon", "play", DAY1))
        self.db.collection("users").document(self.a).update({"balance": 45})
        json.dumps(self.w.withdraw(self.a, "asha@upi", DAY1))
        code = self.w.play(self.a, "dragon", DAY1)
        json.dumps([code, self.w.report(code["code"], self.INSTALLED, None, DAY1)])

    def test_claim_stops_at_the_earning_limit(self):
        self.w.signin(self.a, "A", DAY1)
        for goal, value in (("play", 5), ("levels", 3), ("big", 1)):
            self.progress(self.a, goal, started=True, value=value)
        for day, goal in enumerate(("play", "levels")):
            self.w.claim(self.a, "dragon", goal, DAY1 + timedelta(days=day))
        # No plan: Rs 50 a month, and Rs 8 is used.
        big = self.w.claim(self.a, "dragon", "big", DAY1 + timedelta(days=2))
        self.assertEqual(big["transactions"][0]["amount"], 42)

    def test_a_plan_raises_the_reward(self):
        self.w.signin(self.a, "A", DAY1)
        self.db.collection("memberships").document(self.a).set({
            "planId": "silver", "rewardPercent": 150, "earnLimit": 198,
            "startedAt": DAY1 - timedelta(days=1), "endsAt": DAY1 + timedelta(days=29)})
        self.progress(self.a, "play", value=5)
        # 150% of Rs 3 is Rs 4.50, which goes up to Rs 5.
        self.assertEqual(
            self.w.claim(self.a, "dragon", "play", DAY1)["transactions"][0]["amount"], 5)

    def test_invite_code_pays_both_on_the_first_claim(self):
        code = self.w.signin(self.a, "Asha", DAY1)["profile"]["myCode"]
        self.w.signin(self.b, "Bala K", DAY1)
        self.code("invalid", lambda: self.w.use_code(self.b, "nope", DAY1))
        self.code("own", lambda: self.w.use_code(self.a, code, DAY1))
        self.w.use_code(self.b, f"https://x.test/invite?ref={code.lower()}", DAY1)
        self.code("already_used", lambda: self.w.use_code(self.b, code, DAY1))

        self.progress(self.b, "play", value=5)
        done = self.w.claim(self.b, "dragon", "play", DAY1)
        self.assertEqual([t["amount"] for t in done["transactions"]], [3, 5])
        self.assertTrue(done["profile"]["welcomeBonusPaid"])
        self.assertEqual(self.user(self.b)["balance"], 8)
        self.assertEqual(self.user(self.a)["balance"], 10)
        self.assertEqual(self.entries(self.a)[f"friend_{self.b}"]["title"], "Bala")
        friend = self.db.collection("users").document(self.a) \
            .collection("friends").document(self.b).get().to_dict()
        self.assertEqual(friend["reward"], 10)

        # Only the first claim pays the bonuses.
        self.progress(self.b, "levels", value=3)
        again = self.w.claim(self.b, "dragon", "levels", DAY1 + timedelta(days=1))
        self.assertEqual(len(again["transactions"]), 1)
        self.assertEqual(self.user(self.a)["balance"], 10)

    def test_invite_code_only_in_the_first_week(self):
        code = self.w.signin(self.a, "A", DAY1)["profile"]["myCode"]
        self.w.signin(self.b, "B", DAY1)
        self.code("too_late", lambda: self.w.use_code(self.b, code, DAY1 + timedelta(days=7)))

    # -- playing -----------------------------------------------------------
    INSTALLED = int(DAY1.timestamp() * 1000) - 60_000

    def report(self, code, when, installed=INSTALLED, **goals):
        return self.w.report(code, installed, goals, when)["goal"]

    def goal(self, uid, goal):
        return self.db.collection("users").document(uid).collection("goals") \
            .document(f"dragon__{goal}").get().to_dict()

    def test_a_play_code_lasts_one_day(self):
        self.code("no_profile", lambda: self.w.play(self.a, "dragon", DAY1))
        self.w.signin(self.a, "A", DAY1)
        self.w.signin(self.b, "B", DAY1)
        self.code("unknown_game", lambda: self.w.play(self.a, "nope", DAY1))
        self.code("unknown_game", lambda: self.w.play(self.a, None, DAY1))
        first = self.w.play(self.a, "dragon", DAY1)
        self.assertEqual(first["day"], "2026-12-10")
        self.assertRegex(first["code"], wallet.PLAY_CODE)
        self.assertEqual(self.w.play(self.a, "dragon", DAY1 + timedelta(hours=11)), first)
        self.assertNotEqual(self.w.play(self.b, "dragon", DAY1)["code"], first["code"])

        self.report(first["code"], DAY1 + timedelta(hours=11, minutes=59))
        midnight = DAY1 + timedelta(hours=12)
        self.code("code_expired", lambda: self.report(first["code"], midnight))
        second = self.w.play(self.a, "dragon", midnight)
        self.assertNotEqual(second["code"], first["code"])
        self.code("code_expired", lambda: self.report(first["code"], midnight))
        self.report(second["code"], midnight)

    def test_a_report_is_checked(self):
        self.w.signin(self.a, "A", DAY1)
        code = self.w.play(self.a, "dragon", DAY1)["code"]
        for bad in (None, 5, "", "short", "../../../../../../"):
            self.code("bad_code", lambda: self.report(bad, DAY1))
        self.code("code_expired", lambda: self.report("A" * 16, DAY1))
        for bad in (None, "x", 0, self.INSTALLED // 1000, self.INSTALLED + 3 * 86_400_000):
            self.code("bad_time", lambda: self.report(code, DAY1, installed=bad))
        for bad in (-1, 1.5, "5", True, None, 10 ** 9):
            self.code("bad_goals", lambda: self.report(code, DAY1, play=bad))
        self.code("bad_goals", lambda: self.w.report(code, self.INSTALLED, [1], DAY1))
        self.assertIsNone(self.goal(self.a, "play"))
        # A goal ID the server doesn't know changes nothing.
        self.assertEqual(self.report(code, DAY1, other=5)["value"], 0)

    def test_play_time_opens_the_claim(self):
        self.w.signin(self.a, "A", DAY1)
        code = self.w.play(self.a, "dragon", DAY1)["code"]
        after = lambda minutes: DAY1 + timedelta(minutes=minutes)  # noqa: E731
        self.assertEqual(self.report(code, DAY1),
                         {"id": "play", "title": "Play 5 minutes", "value": 0, "target": 5,
                          "done": False})
        # 30 minutes can't pass in 2, and a lower number changes nothing.
        self.assertEqual(self.report(code, after(2), play=30)["value"], 3)
        self.assertEqual(self.report(code, after(2), play=1)["value"], 3)
        self.code("not_completed", lambda: self.w.claim(self.a, "dragon", "play", after(3)))
        self.assertTrue(self.report(code, after(6), play=6)["done"])
        paid = self.w.claim(self.a, "dragon", "play", after(7))
        self.assertEqual(paid["transactions"][0]["amount"], 3)
        # One goal a day: more playing today doesn't count for the next one.
        self.assertIsNone(self.report(code, after(8), levels=3))
        self.assertIsNone(self.goal(self.a, "levels"))

    def test_play_time_starts_again_the_next_day(self):
        self.w.signin(self.a, "A", DAY1)
        for day, value in ((0, 3), (1, 2)):
            when = DAY1 + timedelta(days=day)
            code = self.w.play(self.a, "dragon", when)["code"]
            self.report(code, when)
            goal = self.report(code, when + timedelta(minutes=9), play=value)
            self.assertEqual(goal["value"], value)
        # Complete but not claimed: it stays claimable the day after.
        self.report(code, when + timedelta(minutes=9), play=5)
        when += timedelta(days=1)
        code = self.w.play(self.a, "dragon", when)["code"]
        self.assertTrue(self.report(code, when, play=0)["done"])
        self.w.claim(self.a, "dragon", "play", when)

    def test_other_goals_add_up_over_the_days(self):
        self.w.signin(self.a, "A", DAY1)
        self.progress(self.a, "play", value=5, claimed=True, claimedAt=DAY1 - timedelta(days=1))
        code = self.w.play(self.a, "dragon", DAY1)["code"]
        self.assertEqual(self.report(code, DAY1, levels=1)["value"], 1)
        self.assertEqual(self.report(code, DAY1, levels=2)["value"], 2)
        self.assertEqual(self.report(code, DAY1, levels=2)["value"], 2)
        # Reinstalled: the game counts from zero, the server goes on from 2.
        later = DAY1 + timedelta(days=2)
        code = self.w.play(self.a, "dragon", later)["code"]
        self.assertEqual(self.report(code, later, levels=0)["value"], 2)
        self.assertTrue(self.report(code, later, levels=1)["done"])

    def test_a_streak_counts_days_in_a_row(self):
        self.w.signin(self.a, "A", DAY1)
        self.db.collection("games").document("dragon").set({**GAME, "goals": [
            {"id": "row", "kind": "streak", "title": "3 days", "reward": 3, "target": 3}]})
        values = []
        for day in (0, 1, 3, 4, 5):
            when = DAY1 + timedelta(days=day)
            code = self.w.play(self.a, "dragon", when)["code"]
            self.report(code, when, row=0)
            self.report(code, when, row=7)
            values.append(self.report(code, when, row=1)["value"])
        self.assertEqual(values, [1, 2, 1, 2, 3])

    def test_reinstalls_are_counted(self):
        self.w.signin(self.a, "A", DAY1)
        code = self.w.play(self.a, "dragon", DAY1)["code"]
        played = self.db.collection("users").document(self.a).collection("games") \
            .document("dragon")
        self.assertNotIn("lastOpenedAt", played.get().to_dict())
        again = lambda: wallet.recent_reinstalls(  # noqa: E731
            played.get().to_dict()["installs"], DAY1)
        month_old = self.INSTALLED - 40 * 86_400_000
        self.report(code, DAY1, installed=month_old)
        self.assertEqual(played.get().to_dict()["lastOpenedAt"], DAY1)
        self.assertEqual(again(), 0)
        for minute in (1, 1, 2, 3):
            self.report(code, DAY1, installed=self.INSTALLED + minute * 1000)
        self.assertEqual(again(), 3)
        # Two phones in turn don't count again.
        self.report(code, DAY1, installed=month_old)
        self.assertEqual(again(), 3)

    def test_withdraw_and_settle(self):
        self.w.signin(self.a, "A", DAY1)
        self.code("bad_upi", lambda: self.w.withdraw(self.a, "not a upi", DAY1))
        self.code("below_minimum", lambda: self.w.withdraw(self.a, "asha@upi", DAY1))
        self.db.collection("users").document(self.a).update({"balance": 45})

        asked = self.w.withdraw(self.a, " asha@upi ", DAY1)
        self.assertEqual(asked["transactions"][0]["amount"], -45)
        self.assertEqual(self.user(self.a)["balance"], 0)
        waiting = self.db.collection("withdrawals").document(asked["withdrawalId"])
        self.assertEqual(waiting.get().to_dict()["status"], "pending")
        self.code("below_minimum", lambda: self.w.withdraw(self.a, "asha@upi", DAY1))

        self.w.settle(asked["withdrawalId"], False, DAY1, "wrong UPI")
        self.assertEqual(self.user(self.a)["balance"], 45)
        self.assertEqual(waiting.get().to_dict()["status"], "rejected")
        self.code("already_settled", lambda: self.w.settle(asked["withdrawalId"], True, DAY1))

        second = self.w.withdraw(self.a, "asha@upi", DAY1 + timedelta(minutes=1))
        self.w.settle(second["withdrawalId"], True, DAY1 + timedelta(hours=1))
        self.assertEqual(self.user(self.a)["balance"], 0)


if __name__ == "__main__":
    unittest.main()
