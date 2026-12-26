"""
Everything that moves money in a player's wallet. The app can read its wallet
from Firestore but can never write it: only this file does.

  POST /api/wallet   {"action": "signin"}
        Makes the player's profile on first sign-in (their invite code, a zero
        balance). Safe to call every time the app starts.

  POST /api/wallet   {"action": "checkin"}
        Today's check-in bonus.

  POST /api/wallet   {"action": "claim", "gameId": "...", "goalId": "..."}
        Pays a goal that is complete, at the plan's rate and within its
        earning limit. Also pays the invite bonuses on the first claim.

  POST /api/wallet   {"action": "useCode", "code": "ABC234"}
        Signs the player up with a friend's invite code.

  POST /api/wallet   {"action": "withdraw", "upiId": "name@bank"}
        Asks for the whole balance to be paid out. The balance goes to zero
        and the request waits in "withdrawals" until you pay it (admin.py).

  POST /api/wallet   {"action": "play", "gameId": "..."}
        Today's play code for a game. The app opens the game with it, and the
        game sends it back with the player's progress (see play.py).

Every call needs the header
    Authorization: Bearer <Firebase ID token of the signed-in user>

Days and months are counted in India time, like plans are.

What this file keeps in Firestore:
  users/{userId}                    balance, myCode, signedUpAt, name,
                                    checkInStreak, lastCheckIn, usedCode,
                                    usedCodeAt, inviterId, welcomeBonusPaid
  users/{userId}/transactions/{id}  kind, title, subtitle, amount,
                                    balanceAfter, createdAt
  users/{userId}/goals/{game__goal} gameId, goalId, started (also written by
                                    the app), value, day and before (the last
                                    day that counted, and the value before
                                    it), claimed, claimedAt, paid
  users/{userId}/games/{gameId}     gameId, day, code (the latest play code),
                                    lastOpenedAt, installs (when the game was
                                    installed, once for each reinstall)
  users/{userId}/friends/{friendId} name, joinedAt, qualifiedAt, reward
  referralCodes/{CODE}              userId
  playCodes/{CODE}                  userId, gameId, day, createdAt, openedAt
  withdrawals/{id}                  userId, upiId, amount, status (pending |
                                    paid | rejected), createdAt
It reads games/{gameId} and memberships/{userId}.
"""

import json
import os
import re
import secrets
import sys
from datetime import datetime, timedelta, timezone

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import mojpay  # noqa: E402
from mojpay import PLAN_TZ, Problem, _when, _whole, now_utc  # noqa: E402

USERS = "users"
GAMES = "games"
CODES = "referralCodes"
WITHDRAWALS = "withdrawals"
PLAY_CODES = "playCodes"
MEMBERSHIPS = mojpay.MEMBERSHIPS

# The same numbers as the app (PlayerProgress and Referrals).
NO_PLAN_LIMIT = 50                  # most that goals pay in a month without a plan
CHECKIN_REWARDS = [1, 1, 1, 1, 2, 2, 3]
MIN_WITHDRAW = 30
INVITER_REWARD = 10
WELCOME_BONUS = 5
MONTHLY_REWARD_CAP = 10             # friends that pay the inviter in one month
CODE_WINDOW = timedelta(days=7)     # a code can be added this long after sign-up

CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
CODE_LENGTH = 6
CODE = re.compile(f"[{CODE_ALPHABET}]{{{CODE_LENGTH}}}")
PLAY_CODE_LENGTH = 16               # long, so that nobody can guess one
PLAY_CODE = re.compile(f"[{CODE_ALPHABET}]{{{PLAY_CODE_LENGTH}}}")
MOST_PER_REPORT = 1_000_000         # no goal comes near this in one day
REINSTALL_WINDOW = timedelta(days=30)
REINSTALLS_TO_CHECK = 3             # this many in the window: look before paying
CODE_IN_LINK = re.compile(r"[?&]ref=([A-Za-z0-9]+)")
DOC_ID = re.compile(r"[A-Za-z0-9_.-]{1,80}")
UPI_ID = re.compile(r"[a-zA-Z0-9.\-_]{2,256}@[a-zA-Z]{2,64}")


def day_of(when: datetime):
    return when.astimezone(PLAN_TZ).date()


def month_start(now: datetime) -> datetime:
    return now.astimezone(PLAN_TZ).replace(day=1, hour=0, minute=0, second=0, microsecond=0)


def percent_of(rupees: int, percent: int) -> int:
    """Whole rupees; half a rupee goes up, as in the app."""
    return (rupees * percent + 50) // 100


def goal_doc_id(game_id: str, goal_id: str) -> str:
    return f"{game_id}__{goal_id}"


def recent_reinstalls(installs, now: datetime) -> int:
    """How often a game was installed again lately. The first install isn't one."""
    return sum(1 for at in sorted(installs or [])[1:] if now - at < REINSTALL_WINDOW)


def counted(goal: dict, saved: dict, amount: int, today) -> dict:
    """
    What to save for a goal when the game says the player did [amount] of it
    with today's code. It only goes up during a day, and a goal that is
    complete stays complete.
    """
    value = _whole(saved.get("value")) or 0
    if value >= (_whole(goal.get("target")) or 1):
        return {}
    kind, last = goal.get("kind"), saved.get("day")
    if last == today.isoformat():
        before = _whole(saved.get("before")) or 0
    elif kind == "playTime":
        before = value = 0          # "play for 5 minutes today" starts again
    elif kind == "streak" and last != (today - timedelta(days=1)).isoformat():
        before = value = 0          # a day was missed
    else:
        before = value
    if kind == "streak":
        amount = min(amount, 1)     # a day counts once
        if not amount:
            return {}
    return {"value": max(value, before + amount), "before": before, "day": today.isoformat()}


def first_name(name) -> str:
    words = name.split() if isinstance(name, str) else []
    return words[0][:20] if words else "Player"


def parse_code(text):
    if not isinstance(text, str):
        return None
    in_link = CODE_IN_LINK.search(text)
    code = (in_link.group(1) if in_link else text.strip()).upper()
    return code if CODE.fullmatch(code) else None


def _plain(value):
    """A saved entry as JSON: times become text."""
    if isinstance(value, datetime):
        return value.astimezone(timezone.utc).isoformat()
    if isinstance(value, dict):
        return {k: _plain(v) for k, v in value.items()}
    if isinstance(value, list):
        return [_plain(v) for v in value]
    return value


class Wallet:
    def __init__(self, db, transactional=None):
        self.db = db
        if transactional is None:
            from google.cloud import firestore
            transactional = firestore.transactional
        self._transactional = transactional

    def _run(self, fn):
        return self._transactional(fn)(self.db.transaction())

    def _user(self, user_id):
        return self.db.collection(USERS).document(user_id)

    @staticmethod
    def _where(tx, collection, field, op, value) -> list:
        """The matching entries, as dicts."""
        from google.cloud.firestore_v1.base_query import FieldFilter
        query = collection.where(filter=FieldFilter(field, op, value))
        return [snap.to_dict() for snap in query.get(transaction=tx)]

    @staticmethod
    def _profile(tx, ref) -> dict:
        user = ref.get(transaction=tx).to_dict() or {}
        if not user.get("myCode"):
            raise Problem(409, "no_profile", "Call signin first.")
        return user

    @staticmethod
    def _entry(tx, user_ref, entry_id, kind, title, subtitle, amount, balance, now):
        """Adds one wallet entry. Returns it, and the balance after it."""
        entry = {"kind": kind, "title": title, "subtitle": subtitle, "amount": amount,
                 "balanceAfter": balance + amount, "createdAt": now}
        tx.set(user_ref.collection("transactions").document(entry_id), entry)
        return {"id": entry_id, **entry}, balance + amount

    # -- sign-in -----------------------------------------------------------
    def signin(self, user_id: str, name, now: datetime) -> dict:
        ref = self._user(user_id)
        codes = ["".join(secrets.choice(CODE_ALPHABET) for _ in range(CODE_LENGTH))
                 for _ in range(5)]

        def step(tx):
            user = ref.get(transaction=tx).to_dict() or {}
            if user.get("myCode"):
                return user
            free = None
            for code in codes:
                code_ref = self.db.collection(CODES).document(code)
                if not code_ref.get(transaction=tx).exists:
                    free = code_ref
                    break
            if free is None:
                raise Problem(500, "try_again", "Could not make an invite code.")
            profile = {"myCode": free.id, "signedUpAt": now, "balance": 0,
                       "checkInStreak": 0, "name": first_name(name)}
            tx.set(free, {"userId": user_id, "createdAt": now})
            tx.set(ref, profile, merge=True)
            return profile

        return {"profile": _plain(self._run(step))}

    # -- daily check-in ----------------------------------------------------
    def checkin(self, user_id: str, now: datetime) -> dict:
        ref = self._user(user_id)
        today = day_of(now)

        def step(tx):
            user = self._profile(tx, ref)
            last = _when(user.get("lastCheckIn"))
            last_day = day_of(last) if last else None
            if last_day == today:
                raise Problem(409, "already_checked_in", "Already checked in today.")
            kept = last_day == today - timedelta(days=1)
            streak = (_whole(user.get("checkInStreak")) or 0) if kept else 0
            cycle_day = streak % 7 + 1
            entry, balance = self._entry(
                tx, ref, f"checkin_{today:%Y%m%d}", "dailyBonus", str(cycle_day), "",
                CHECKIN_REWARDS[cycle_day - 1], _whole(user.get("balance")) or 0, now)
            patch = {"checkInStreak": streak + 1, "lastCheckIn": now, "balance": balance}
            tx.update(ref, patch)
            return {"transactions": [entry], "profile": patch}

        return _plain(self._run(step))

    # -- claiming a goal ---------------------------------------------------
    def claim(self, user_id: str, game_id, goal_id, now: datetime) -> dict:
        if not (isinstance(game_id, str) and DOC_ID.fullmatch(game_id)
                and isinstance(goal_id, str) and DOC_ID.fullmatch(goal_id)):
            raise Problem(400, "unknown_goal", "gameId or goalId is missing.")
        ref = self._user(user_id)
        today = day_of(now)

        def step(tx):
            user = self._profile(tx, ref)
            game = self.db.collection(GAMES).document(game_id).get(transaction=tx).to_dict()
            if game is None or game.get("active") is False:
                raise Problem(404, "unknown_goal", "No such game.")
            # Installing is the app's business (it remembers it on the phone),
            # so an install goal in an old game entry is passed over.
            goals = [g for g in game.get("goals") or []
                     if isinstance(g, dict) and g.get("kind") != "install"]
            goal = next((g for g in goals if g.get("id") == goal_id), None)
            if goal is None:
                raise Problem(404, "unknown_goal", "No such goal.")

            saved = {s["goalId"]: s for s in self._where(
                tx, ref.collection("goals"), "gameId", "==", game_id) if "goalId" in s}

            def done(g):
                return saved.get(g.get("id"), {})

            if done(goal).get("claimed"):
                raise Problem(409, "already_claimed", "This goal is already claimed.")
            # Goals open one at a time, in order, and one a day in each game.
            for g in goals:
                if g.get("id") == goal_id:
                    break
                if not done(g).get("claimed"):
                    raise Problem(409, "not_open", "An earlier goal comes first.")
            for g in goals:
                at = _when(done(g).get("claimedAt"))
                if at and day_of(at) == today:
                    raise Problem(409, "tomorrow", "The next goal opens tomorrow.")
            # "value" is written only by progress tracking, never by the app.
            target = _whole(goal.get("target")) or 1
            if (_whole(done(goal).get("value")) or 0) < target:
                raise Problem(409, "not_completed", "This goal is not complete yet.")

            # The plan's rate, and what is left of its earning limit.
            plan = (self.db.collection(MEMBERSHIPS).document(user_id)
                    .get(transaction=tx).to_dict()) or {}
            started, ends = _when(plan.get("startedAt")), _when(plan.get("endsAt"))
            active = bool(started and ends and started <= now < ends)
            percent = (_whole(plan.get("rewardPercent")) or 100) if active else 100
            limit = (_whole(plan.get("earnLimit")) or 0) if active else NO_PLAN_LIMIT
            period = started if active else max(month_start(now), ends or month_start(now))
            earned = sum(
                _whole(t.get("amount")) or 0 for t in
                self._where(tx, ref.collection("transactions"), "createdAt", ">=", period)
                if t.get("kind") == "goalReward")
            payout = min(percent_of(_whole(goal.get("reward")) or 0, percent),
                         max(0, limit - earned))
            if payout <= 0:
                raise Problem(409, "limit_reached", "The earning limit is used up.")

            # First claim after joining with a code: both sides get their bonus.
            inviter_id = user.get("inviterId")
            welcome = bool(user.get("usedCode")) and not user.get("welcomeBonusPaid")
            inviter_ref = inviter = None
            if welcome and isinstance(inviter_id, str) and inviter_id != user_id:
                inviter_ref = self._user(inviter_id)
                inviter = inviter_ref.get(transaction=tx).to_dict()
                rewarded = sum(
                    1 for f in self._where(tx, inviter_ref.collection("friends"),
                                           "qualifiedAt", ">=", month_start(now))
                    if (_whole(f.get("reward")) or 0) > 0)

            # Everything is read; now write.
            progress = {"gameId": game_id, "goalId": goal_id, "claimed": True,
                        "claimedAt": now, "paid": payout}
            tx.set(ref.collection("goals").document(goal_doc_id(game_id, goal_id)),
                   progress, merge=True)
            balance = _whole(user.get("balance")) or 0
            entry, balance = self._entry(
                tx, ref, "goal_" + goal_doc_id(game_id, goal_id), "goalReward",
                str(goal.get("title") or ""), str(game.get("name") or ""), payout, balance, now)
            entries = [entry]
            patch = {}
            if welcome:
                # A moment later, so it sorts after the goal's own entry.
                entry, balance = self._entry(
                    tx, ref, "welcome", "referralBonus", user["usedCode"], "welcome",
                    WELCOME_BONUS, balance, now + timedelta(milliseconds=1))
                entries.append(entry)
                patch["welcomeBonusPaid"] = True
            if inviter:
                reward = INVITER_REWARD if rewarded < MONTHLY_REWARD_CAP else 0
                tx.set(inviter_ref.collection("friends").document(user_id),
                       {"name": user.get("name") or "Player", "qualifiedAt": now,
                        "reward": reward}, merge=True)
                if reward:
                    _, inviter_balance = self._entry(
                        tx, inviter_ref, f"friend_{user_id}", "referralBonus",
                        user.get("name") or "Player", "friend", reward,
                        _whole(inviter.get("balance")) or 0, now)
                    tx.update(inviter_ref, {"balance": inviter_balance})
            patch["balance"] = balance
            tx.update(ref, patch)
            return {"transactions": entries, "goal": progress, "profile": patch}

        return _plain(self._run(step))

    # -- playing -----------------------------------------------------------
    def play(self, user_id: str, game_id, now: datetime) -> dict:
        """The code to open a game with. It is the same all day."""
        if not (isinstance(game_id, str) and DOC_ID.fullmatch(game_id)):
            raise Problem(400, "unknown_game", "gameId is missing.")
        ref = self._user(user_id)
        played_ref = ref.collection("games").document(game_id)
        today = day_of(now).isoformat()
        fresh = "".join(secrets.choice(CODE_ALPHABET) for _ in range(PLAY_CODE_LENGTH))

        def step(tx):
            self._profile(tx, ref)
            game = self.db.collection(GAMES).document(game_id).get(transaction=tx).to_dict()
            if game is None or game.get("active") is False:
                raise Problem(404, "unknown_game", "No such game.")
            old = played_ref.get(transaction=tx).to_dict() or {}
            if old.get("code") and old.get("day") == today:
                return {"code": old["code"], "day": today}
            if old.get("code"):
                tx.delete(self.db.collection(PLAY_CODES).document(old["code"]))
            tx.set(self.db.collection(PLAY_CODES).document(fresh),
                   {"userId": user_id, "gameId": game_id, "day": today, "createdAt": now})
            tx.set(played_ref, {"gameId": game_id, "code": fresh, "day": today}, merge=True)
            return {"code": fresh, "day": today}

        return self._run(step)

    def report(self, code, installed_at, amounts, now: datetime) -> dict:
        """
        A game says that it was opened with [code], when it was installed
        (milliseconds since 1970), and how much of each goal was done with this
        code. Only the goal that is open today counts. Returns that goal.
        """
        if not (isinstance(code, str) and PLAY_CODE.fullmatch(code)):
            raise Problem(400, "bad_code", "code is missing or not a play code.")
        installed_ms = _whole(installed_at)
        if installed_ms is None or not 1_000_000_000_000 < installed_ms \
                < (now.timestamp() + 86400) * 1000:
            raise Problem(400, "bad_time", "installedAt must be milliseconds since 1970.")
        installed = datetime.fromtimestamp(installed_ms // 1000, timezone.utc)
        amounts = {} if amounts is None else amounts
        if not isinstance(amounts, dict) or any(
                _whole(n) is None or not 0 <= n <= MOST_PER_REPORT for n in amounts.values()):
            raise Problem(400, "bad_goals", "goals must be whole numbers by goal ID.")
        code_ref = self.db.collection(PLAY_CODES).document(code)
        today = day_of(now)

        def step(tx):
            opened = code_ref.get(transaction=tx).to_dict()
            if opened is None or opened.get("day") != today.isoformat():
                raise Problem(410, "code_expired", "Open the game from Testora again.")
            game_id = opened["gameId"]
            ref = self._user(opened["userId"])
            played_ref = ref.collection("games").document(game_id)
            game = self.db.collection(GAMES).document(game_id).get(transaction=tx).to_dict()
            if game is None or game.get("active") is False:
                raise Problem(404, "unknown_game", "This game is no longer on offer.")
            played = played_ref.get(transaction=tx).to_dict() or {}
            saved = {s["goalId"]: s for s in self._where(
                tx, ref.collection("goals"), "gameId", "==", game_id) if "goalId" in s}

            # Everything is read; now write.
            opened_at = _when(opened.get("openedAt"))
            installs = played.get("installs") or []
            if opened_at is None or installed not in installs:
                tx.set(played_ref, {"lastOpenedAt": now,
                                    "installs": sorted({*installs, installed})[-20:]}, merge=True)
            if opened_at is None:
                opened_at = now
                tx.update(code_ref, {"openedAt": now})

            # The goal that is open today: the first one not claimed, unless
            # another one was already claimed today.
            goals = [g for g in game.get("goals") or []
                     if isinstance(g, dict) and g.get("kind") != "install"]
            claims = [_when(s.get("claimedAt")) for s in saved.values() if s.get("claimed")]
            goal = next((g for g in goals if not saved.get(g.get("id"), {}).get("claimed")), None)
            if goal is None or any(at and day_of(at) == today for at in claims):
                return {"goal": None}
            done = saved.get(goal["id"], {})
            if goal["id"] in amounts:
                amount = _whole(amounts[goal["id"]])
                if goal.get("kind") == "playTime" and (goal.get("unit") or "min") == "min":
                    # Nobody plays longer than the time since the game was opened.
                    amount = min(amount, int((now - opened_at).total_seconds() // 60) + 1)
                change = counted(goal, done, amount, today)
                if any(done.get(k) != v for k, v in change.items()):
                    tx.set(ref.collection("goals").document(goal_doc_id(game_id, goal["id"])),
                           {"gameId": game_id, "goalId": goal["id"], "started": True, **change},
                           merge=True)
                done = {**done, **change}
            value, target = _whole(done.get("value")) or 0, _whole(goal.get("target")) or 1
            return {"goal": {"id": goal["id"], "title": str(goal.get("title") or ""),
                             "value": min(value, target), "target": target,
                             "done": value >= target}}

        return self._run(step)

    # -- invite codes ------------------------------------------------------
    def use_code(self, user_id: str, text, now: datetime) -> dict:
        code = parse_code(text)
        if code is None:
            raise Problem(400, "invalid", "This is not an invite code.")
        ref = self._user(user_id)

        def step(tx):
            user = self._profile(tx, ref)
            if user.get("myCode") == code:
                raise Problem(409, "own", "This is your own code.")
            if user.get("usedCode"):
                raise Problem(409, "already_used", "A code was already used.")
            signed_up = _when(user.get("signedUpAt"))
            if signed_up and now >= signed_up + CODE_WINDOW:
                raise Problem(409, "too_late", "Codes can be added in the first 7 days.")
            owner = self.db.collection(CODES).document(code).get(transaction=tx).to_dict()
            inviter_id = (owner or {}).get("userId")
            if not isinstance(inviter_id, str):
                raise Problem(400, "invalid", "This is not an invite code.")
            if inviter_id == user_id:
                raise Problem(409, "own", "This is your own code.")
            patch = {"usedCode": code, "usedCodeAt": now, "inviterId": inviter_id}
            tx.update(ref, patch)
            tx.set(self._user(inviter_id).collection("friends").document(user_id),
                   {"name": user.get("name") or "Player", "joinedAt": now,
                    "qualifiedAt": None, "reward": 0})
            return {"profile": patch}

        return _plain(self._run(step))

    # -- withdrawals -------------------------------------------------------
    def withdraw(self, user_id: str, upi_id, now: datetime) -> dict:
        upi_id = upi_id.strip() if isinstance(upi_id, str) else ""
        if not UPI_ID.fullmatch(upi_id):
            raise Problem(400, "bad_upi", "This is not a UPI ID.")
        ref = self._user(user_id)
        request = self.db.collection(WITHDRAWALS).document()

        def step(tx):
            user = self._profile(tx, ref)
            balance = _whole(user.get("balance")) or 0
            if balance < MIN_WITHDRAW:
                raise Problem(409, "below_minimum",
                              f"The balance is below Rs {MIN_WITHDRAW}.")
            tx.set(request, {"userId": user_id, "upiId": upi_id, "amount": balance,
                             "status": "pending", "createdAt": now})
            entry, balance = self._entry(
                tx, ref, f"withdrawal_{request.id}", "withdrawal", upi_id, "",
                -balance, balance, now)
            tx.update(ref, {"balance": balance})
            return {"transactions": [entry], "profile": {"balance": balance},
                    "withdrawalId": request.id}

        return _plain(self._run(step))

    # -- for admin.py ------------------------------------------------------
    def settle(self, withdrawal_id: str, paid: bool, now: datetime, note: str = "") -> dict:
        """Marks a waiting request paid, or rejects it and gives the money back."""
        request = self.db.collection(WITHDRAWALS).document(withdrawal_id)

        def step(tx):
            data = request.get(transaction=tx).to_dict()
            if data is None:
                raise Problem(404, "no_such_withdrawal", "No such withdrawal.")
            if data.get("status") != "pending":
                raise Problem(409, "already_settled", f"It is already {data.get('status')}.")
            change = {"status": "paid" if paid else "rejected", "settledAt": now, "note": note}
            if not paid:
                ref = self._user(data["userId"])
                user = ref.get(transaction=tx).to_dict() or {}
                _, balance = self._entry(
                    tx, ref, f"refund_{withdrawal_id}", "withdrawal", data["upiId"], "refund",
                    data["amount"], _whole(user.get("balance")) or 0, now)
                tx.update(ref, {"balance": balance})
            tx.update(request, change)
            return {**data, **change}

        return _plain(self._run(step))


_wallet = None


def get_wallet() -> Wallet:
    global _wallet
    if _wallet is None:
        _wallet = Wallet(mojpay.get_store().db)
    return _wallet


def verify_user(id_token: str) -> dict:
    """Who a valid ID token belongs to: {"uid", "name"}. Raises Problem(401) otherwise."""
    from firebase_admin import auth
    app = mojpay.firebase_app()
    try:
        claims = auth.verify_id_token(id_token, app=app)
    except Exception:
        raise Problem(401, "not_signed_in", "The login has expired or is not valid.")
    return {"uid": claims["uid"], "name": claims.get("name")}


def run(wallet: Wallet, user: dict, request: dict, now: datetime) -> dict:
    uid = user["uid"]
    action = request.get("action")
    if action == "signin":
        return wallet.signin(uid, user.get("name"), now)
    if action == "checkin":
        return wallet.checkin(uid, now)
    if action == "claim":
        return wallet.claim(uid, request.get("gameId"), request.get("goalId"), now)
    if action == "useCode":
        return wallet.use_code(uid, request.get("code"), now)
    if action == "withdraw":
        return wallet.withdraw(uid, request.get("upiId"), now)
    if action == "play":
        return wallet.play(uid, request.get("gameId"), now)
    raise Problem(400, "unknown_action", "action is missing or not known.")


class handler(mojpay.handler):
    """The same answers, sign-in check and CORS as the payment endpoint."""

    def _get(self):
        raise Problem(405, "post_only", "Use POST.")

    def _post(self):
        header = self.headers.get("Authorization") or ""
        if not header.lower().startswith("bearer ") or not header[7:].strip():
            raise Problem(401, "not_signed_in", "Send the Firebase ID token in the "
                                                "Authorization header.")
        user = verify_user(header[7:].strip())
        return 200, run(get_wallet(), user, self._body(), now_utc())

    def _body(self) -> dict:
        length = int(self.headers.get("Content-Length") or 0)
        if length > 4096:
            raise Problem(413, "too_large", "The request is too large.")
        try:
            request = json.loads(self.rfile.read(length) or b"{}")
        except ValueError:
            raise Problem(400, "bad_json", "The body must be JSON.")
        if not isinstance(request, dict):
            raise Problem(400, "bad_json", "The body must be a JSON object.")
        return request
