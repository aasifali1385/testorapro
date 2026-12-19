"""
Paytm QR payments for plans: create an order, check it, cancel it, and mark it
paid from Paytm's mail.

  POST /api/mojpay                 Create an order for a plan. Body: {"productId": "starter"}
                                   The price comes from that plan in the "plans"
                                   collection, never from the app. Returns the order
                                   ID and the UPI string for the QR. Paying the order
                                   starts the plan for the user ("memberships").

  POST /api/mojpay                 Cancel the caller's own unpaid order.
                                   Body: {"cancelOrderId": "ORD..."}
                                   A payment that still arrives for it is recorded
                                   and marks it paid.

  GET  /api/mojpay?orderId=ORD...  Status of the caller's own order. Also checks
                                   Gmail for new Paytm mails, at most once every
                                   MIN_CHECK_GAP_SECONDS for everyone.

  GET  /api/mojpay?sweep=1         Only checks Gmail. Needs the header
                                   "X-Sweep-Key: <SWEEP_KEY>". Call it every few
                                   minutes from your own scheduler so payments that
                                   arrive after the user closed the app are recorded.

Every call except the sweep needs the header
    Authorization: Bearer <Firebase ID token of the signed-in user>

The app never tells this file that something is paid. An order becomes "paid"
only when a mail from Paytm, verified by Gmail, names that order ID and the
same amount.

The plans themselves are entries you add in Firestore (plans/{planId}).

On your own PC (uses the real Gmail account and the real Firestore):
    python mojpay.py sweep
    python mojpay.py status <orderId>
"""

import email
import email.policy
import glob
import hmac
import html
import imaplib
import json
import math
import os
import re
import secrets
import sys
import time
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from email.utils import parseaddr, parsedate_to_datetime
from http.server import BaseHTTPRequestHandler
from urllib.parse import parse_qs, urlparse

# ---------------------------------------------------------------------------
# SETTINGS
#
# An environment variable of the same name (Vercel -> Project Settings ->
# Environment Variables, or the .env file next to this file on your PC)
# wins over the value typed here. Keep passwords and keys in environment
# variables, not in this file.
# ---------------------------------------------------------------------------
GMAIL_ADDRESS = ""
GMAIL_APP_PASSWORD = ""
PAYTM_SENDER = "no-reply@paytm.com"

# The full text inside your Paytm QR. Every order's QR is this text plus the
# amount and the order ID.
UPI_QR_BASE = "upi://pay?pa=paytmqr281005050101lw98gw46ntlo@paytm&pn=Paytm%20Merchant&mc=5499&mode=02&orgid=000000&paytmqr=281005050101LW98GW46NTLO&sign=MEQCIBXzu63cgg6cvXjSs2iakJ6Y7ZHqg3b8bjBiBvLcDb7oAiAqQRuyhixwRIfxGwghBCrE8Wd7LTDUNj80G61BJyEd8g==&tn=Verified Paytm Account"

# Any long random string. Required by GET /api/mojpay?sweep=1.
SWEEP_KEY = ""

# The Firebase service account key.
#   On Vercel: put the whole content of the JSON file in the environment
#              variable FIREBASE_SERVICE_ACCOUNT.
#   On your PC: leave this empty; the *firebase-adminsdk*.json file next to
#              this file, or in the folder above, is found automatically. Or
#              put the file's name here. Never paste the key itself here.
FIREBASE_KEY_FILE = ""

# A plan's price must be inside this range.
MIN_AMOUNT = 1                  # Rs 1
MAX_AMOUNT = 100_000            # Rs 1,00,000

ORDER_TTL_SECONDS = 180         # how long the QR is valid
EXPIRE_GRACE_SECONDS = 20       # extra wait for the mail before "expired"
LATE_CHECK_SECONDS = 600        # keep checking Gmail this long after expiry
MIN_CHECK_GAP_SECONDS = 10      # Gmail is opened at most once in this many seconds
MAX_PENDING_PER_USER = 3        # unpaid, unexpired orders one user may hold
POLL_SECONDS = 10               # told to the app: how often to ask
MIN_POLL_GAP_SECONDS = 9        # one order is answered at most once in this many
                                # seconds; earlier GET calls are refused (429).
                                # One less than POLL_SECONDS, so an app that asks
                                # exactly on time is never refused.

# Which websites may call this from a browser (Flutter web). "*" = any site.
# That is safe here: every call needs the user's Firebase token and no cookies
# are used. To allow one site only, put its address, e.g. "https://myapp.example".
# Phone apps ignore this.
CORS_ORIGIN = "*"

IMAP_HOST = "imap.gmail.com"
IMAP_PORT = 993
IMAP_TIMEOUT_SECONDS = 8
DKIM_DOMAIN = "paytm.com"
MAX_MAILS_PER_CHECK = 20
FIRST_RUN_LOOKBACK_SECONDS = 900

ORDERS = "orders"
PAYMENTS = "payments"
PLANS = "plans"
MEMBERSHIPS = "memberships"

# Plans last one month, counted in this time zone (India), like the app does.
PLAN_TZ = timezone(timedelta(hours=5, minutes=30))

STATE_DOC = ("system", "paytmMail")


def setting(name: str) -> str:
    """The environment variable of this name if set, else the value typed above."""
    return os.environ.get(name, "").strip() or str(globals().get(name, "")).strip()


class Problem(Exception):
    """An error to send back to the caller."""

    def __init__(self, status: int, code: str, message: str, **extra):
        super().__init__(message)
        self.status = status
        self.code = code
        self.extra = extra       # more fields for the answer


def now_utc() -> datetime:
    return datetime.now(timezone.utc)


# ---------------------------------------------------------------------------
# Reading Paytm's mail
#
# Patterns are taken from a real mail:
#   Subject: Rs. 2.00 paid at Dec 16, 2026, 2:46 PM
#   Body:    Payment Received / ₹ 2 / Rupees Two only / ... / Order ID: ORDER20261216001
# ---------------------------------------------------------------------------
NUMBER = r"([0-9][0-9,]*(?:\.[0-9]{1,2})?)"
SUBJECT_AMOUNT = re.compile(r"^\s*(?:Rs\.?|₹|INR)\s*" + NUMBER + r"\s+paid\b", re.I)
BODY_AMOUNT = re.compile(r"Payment\s+Received\s*(?:₹|Rs\.?|INR)\s*" + NUMBER, re.I)
ORDER_ID = re.compile(r"Order\s*ID\s*[:#-]?\s*([A-Za-z0-9_-]{4,40})", re.I)
PAYER = re.compile(r"\bFrom\s+(.{3,80}?)\s+In\s+Account\s+of\b", re.I | re.S)
OUR_ORDER_ID = re.compile(r"[A-Z0-9]{6,35}")
MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


@dataclass
class Mail:
    uid: int
    gmail_id: str            # Gmail's own permanent ID of the message
    received: datetime       # when Gmail received it
    sender: str
    subject: str
    body: str
    auth_results: str        # the Authentication-Results header Gmail wrote


def parse_payment(subject: str, body: str):
    """
    None if this is not a "payment received" mail. Otherwise a dict with
    amount (in rupees) and orderId, either of which can be None if not found.
    """
    in_subject = SUBJECT_AMOUNT.search(subject)
    in_body = BODY_AMOUNT.search(body)
    if not in_subject and not in_body:
        return None
    subject_amount = rupees(in_subject.group(1)) if in_subject else None
    body_amount = rupees(in_body.group(1)) if in_body else None
    order = ORDER_ID.search(body)
    payer = PAYER.search(body)
    return {
        # The subject always shows the full amount ("Rs. 2.00"), so it is preferred.
        "amount": subject_amount if subject_amount is not None else body_amount,
        "subjectAmount": subject_amount,
        "bodyAmount": body_amount,
        "orderId": order.group(1) if order else None,
        "payer": re.sub(r"\s+", " ", payer.group(1)).strip() if payer else None,
    }


def rupees(text: str):
    """
    The amount in rupees: '1,499.00' -> 1499. All our prices are whole rupees,
    so an amount with a fraction ('1,499.07' -> 1499.07) never matches an order.
    """
    m = re.fullmatch(r"(\d+)(?:\.(\d{1,2}))?", text.replace(",", "").strip())
    if not m:
        return None
    fraction = int((m.group(2) or "0").ljust(2, "0"))
    return int(m.group(1)) if fraction == 0 else int(m.group(1)) + fraction / 100


def dkim_passes(auth_results, domain: str) -> bool:
    """True if Gmail recorded a passing DKIM signature for the domain or a subdomain."""
    if not auth_results or not re.match(r"\s*mx\.google\.com\s*;", auth_results, re.I):
        return False
    for m in re.finditer(r"dkim=pass\b[^;]*?header\.(?:i|d)=(?:[^\s;@]*@)?([A-Za-z0-9.-]+)",
                         auth_results, re.I):
        signed = m.group(1).lower().rstrip(".")
        if signed == domain or signed.endswith("." + domain):
            return True
    return False


def html_to_text(markup: str) -> str:
    text = re.sub(r"<(script|style)[\s\S]*?</\1>", " ", markup or "", flags=re.I)
    text = re.sub(r"<br\s*/?>|</(p|div|tr|td|th|li|h[1-6])>", "\n", text, flags=re.I)
    text = html.unescape(re.sub(r"<[^>]+>", " ", text))
    text = re.sub(r"[ \t ]+", " ", text)
    return re.sub(r"\n\s*\n+", "\n", text).strip()


def _body_text(msg) -> str:
    """The plain-text part, followed by the HTML part reduced to text."""
    pieces = []
    for kind in ("plain", "html"):
        try:
            part = msg.get_body(preferencelist=(kind,))
            content = part.get_content() if part is not None else ""
        except (KeyError, LookupError, ValueError):
            content = ""
        pieces.append(html_to_text(content) if kind == "html" else content)
    return "\n".join(p for p in pieces if p).replace(" ", " ").strip()


# ---------------------------------------------------------------------------
# Gmail over IMAP
# ---------------------------------------------------------------------------
def _imap_login() -> imaplib.IMAP4_SSL:
    address = setting("GMAIL_ADDRESS")
    password = setting("GMAIL_APP_PASSWORD").replace(" ", "")
    if not address or not password:
        raise Problem(503, "not_configured", "GMAIL_ADDRESS and GMAIL_APP_PASSWORD are not set.")
    imap = imaplib.IMAP4_SSL(IMAP_HOST, IMAP_PORT, timeout=IMAP_TIMEOUT_SECONDS)
    try:
        imap.login(address, password)
    except imaplib.IMAP4.error:
        imap.shutdown()
        raise
    return imap


def _all_mail_folder(imap) -> str:
    """The "All Mail" folder, found by its \\All marker. Falls back to INBOX."""
    status, lines = imap.list()
    if status == "OK":
        for line in lines:
            m = re.match(rb'\((?P<flags>[^)]*)\) (?:"[^"]*"|NIL) (?P<name>.+)', line or b"")
            if m and rb"\All" in m.group("flags"):
                return m.group("name").decode("ascii", "replace").strip()
    return "INBOX"


def fetch_new_mails(cursor: dict, now: datetime):
    """
    Mails from the Paytm sender that are newer than the cursor, oldest first.

    cursor is {"uidValidity": int or None, "lastUid": int}. Returns
    (mails, uid_validity, skipped_up_to): skipped_up_to is the highest mail
    number that was deliberately left out (only on the very first run, when
    old mails are not replayed).
    """
    sender = setting("PAYTM_SENDER").lower()
    imap = _imap_login()
    try:
        folder = _all_mail_folder(imap)
        status, _ = imap.select(folder, readonly=True)
        if status != "OK":
            raise Problem(502, "gmail_error", "Could not open the mail folder.")
        _, validity_data = imap.response("UIDVALIDITY")
        try:
            validity = int(validity_data[0])
        except (TypeError, ValueError, IndexError):
            validity = 0

        last_uid = int(cursor.get("lastUid") or 0)
        first_run = not last_uid or cursor.get("uidValidity") != validity
        if first_run:
            last_uid = 0
            day = now - timedelta(days=1)
            criteria = ("SINCE", f"{day.day:02d}-{MONTHS[day.month - 1]}-{day.year}")
        else:
            criteria = ("UID", f"{last_uid + 1}:*")
        status, data = imap.uid("SEARCH", None, "FROM", f'"{sender}"', *criteria)
        if status != "OK":
            raise Problem(502, "gmail_error", "Gmail rejected the search.")
        # "n:*" always includes the newest mail, even when it is older than n.
        uids = sorted(u for u in (int(x) for x in (data[0] or b"").split()) if u > last_uid)

        skipped_up_to = 0
        if first_run and len(uids) > MAX_MAILS_PER_CHECK:
            skipped_up_to = uids[-MAX_MAILS_PER_CHECK - 1]
        uids = uids[-MAX_MAILS_PER_CHECK:] if first_run else uids[:MAX_MAILS_PER_CHECK]

        mails = []
        if uids:
            status, data = imap.uid("FETCH", ",".join(map(str, uids)),
                                    "(X-GM-MSGID INTERNALDATE BODY.PEEK[])")
            if status != "OK":
                raise Problem(502, "gmail_error", "Gmail rejected the fetch.")
            mails = sorted(_read_fetch_response(data, validity), key=lambda m: m.uid)

        if first_run:
            # Do not replay old payments the first time this runs.
            oldest = now - timedelta(seconds=FIRST_RUN_LOOKBACK_SECONDS)
            old = [m for m in mails if m.received < oldest]
            if old:
                skipped_up_to = max(skipped_up_to, old[-1].uid)
            mails = [m for m in mails if m.received >= oldest]
        return mails, validity, skipped_up_to
    finally:
        try:
            imap.logout()
        except Exception:
            pass


def _read_fetch_response(data: list, validity: int) -> list:
    """
    A FETCH reply is a list where each mail is a (description, raw bytes)
    pair, followed by a closing piece that can also carry part of the description.
    """
    mails = []
    for i, item in enumerate(data):
        if not isinstance(item, tuple):
            continue
        tail = data[i + 1] if i + 1 < len(data) and isinstance(data[i + 1], bytes) else b""
        described = item[0] + b" " + tail
        uid = re.search(rb"\bUID (\d+)", described)
        gmail_id = re.search(rb"X-GM-MSGID (\d+)", described)
        if not uid:
            continue
        msg = email.message_from_bytes(item[1], policy=email.policy.default)

        received = None
        stamp = imaplib.Internaldate2tuple(described)
        if stamp:
            received = datetime.fromtimestamp(time.mktime(stamp), timezone.utc)
        else:
            try:
                received = parsedate_to_datetime(str(msg["Date"])).astimezone(timezone.utc)
            except (TypeError, ValueError):
                pass

        # The topmost Authentication-Results header is the one Gmail wrote when
        # it received the mail. Copies further down could be faked by the sender.
        auth_headers = msg.get_all("Authentication-Results") or []
        mails.append(Mail(
            uid=int(uid.group(1)),
            gmail_id=(gmail_id.group(1).decode() if gmail_id
                      else f"uid-{validity}-{uid.group(1).decode()}"),
            received=received or now_utc(),
            sender=parseaddr(str(msg["From"] or ""))[1].lower(),
            subject=str(msg["Subject"] or ""),
            body=_body_text(msg),
            auth_results=re.sub(r"\s+", " ", str(auth_headers[0])) if auth_headers else "",
        ))
    return mails


# ---------------------------------------------------------------------------
# Firestore
#
#   Every amount is in whole rupees.
#
#   orders/{orderId}     userId, status (pending | paid | expired | cancelled), amount,
#                        productId, createdAt, expiresAt,
#                        then paidAt, paidAmount, paymentId, paidLate
#                        and for a plan: plan {planId, rewardPercent, earnLimit}
#   plans/{planId}       name, price, rewardPercent, color, offerPercent,
#                        offerUntil, active
#   memberships/{userId} the plan the user bought last: planId, rewardPercent,
#                        earnLimit, paid, startedAt, endsAt, orderId
#   payments/gmail_{id}  one per Paytm payment mail: status (matched |
#                        unmatched | rejected), reason, orderId, amount, ...
#   system/paytmMail     which mails are done, and when Gmail was last checked
# ---------------------------------------------------------------------------
class Store:
    def __init__(self, db, transactional=None):
        self.db = db
        if transactional is None:
            from google.cloud import firestore
            transactional = firestore.transactional
        self._transactional = transactional

    def _run(self, fn):
        return self._transactional(fn)(self.db.transaction())

    def _order(self, order_id):
        return self.db.collection(ORDERS).document(order_id)

    def _state(self):
        return self.db.collection(STATE_DOC[0]).document(STATE_DOC[1])

    # -- orders ------------------------------------------------------------
    def get_order(self, order_id: str):
        snap = self._order(order_id).get()
        return snap.to_dict() if snap.exists else None

    def get_plan(self, plan_id: str):
        snap = self.db.collection(PLANS).document(plan_id).get()
        return snap.to_dict() if snap.exists else None

    def claim_poll(self, order_id: str, user_id: str, now: datetime, min_gap_seconds: float):
        """
        Notes that the owner asked about this order now, and returns the order.
        Returns None if this user has no such order, or the number of seconds
        still to wait if they asked less than min_gap_seconds ago.
        """
        def step(tx):
            ref = self._order(order_id)
            snap = ref.get(transaction=tx)
            order = snap.to_dict() if snap.exists else None
            if order is None or order.get("userId") != user_id:
                return None
            last = order.get("lastPolledAt")
            if last is not None:
                waited = (now - last).total_seconds()
                if 0 <= waited < min_gap_seconds:
                    return min_gap_seconds - waited
            tx.update(ref, {"lastPolledAt": now})
            return order
        return self._run(step)

    def create_order(self, order_id: str, data: dict) -> bool:
        """False if an order with this ID already exists."""
        def step(tx):
            ref = self._order(order_id)
            if ref.get(transaction=tx).exists:
                return False
            tx.set(ref, data)
            return True
        return self._run(step)

    def open_orders(self, user_id: str, now: datetime) -> int:
        """How many unpaid orders of this user are still within their time."""
        from google.cloud.firestore_v1.base_query import FieldFilter
        query = (self.db.collection(ORDERS)
                 .where(filter=FieldFilter("userId", "==", user_id))
                 .where(filter=FieldFilter("status", "==", "pending"))
                 .limit(50))
        return sum(1 for snap in query.stream()
                   if (snap.to_dict().get("expiresAt") or now) > now)

    def expire_order(self, order_id: str, now: datetime):
        """Marks a pending order expired. Returns the order as it is afterwards."""
        def step(tx):
            ref = self._order(order_id)
            snap = ref.get(transaction=tx)
            if not snap.exists:
                return None
            order = snap.to_dict()
            if order.get("status") == "pending":
                change = {"status": "expired", "expiredAt": now}
                tx.update(ref, change)
                order.update(change)
            return order
        return self._run(step)

    def cancel_order(self, order_id: str, user_id: str, now: datetime):
        """
        Marks the user's own pending order cancelled. Returns the order as it
        is afterwards (a paid order stays paid), or None if they have no such order.
        """
        def step(tx):
            ref = self._order(order_id)
            snap = ref.get(transaction=tx)
            order = snap.to_dict() if snap.exists else None
            if order is None or order.get("userId") != user_id:
                return None
            if order.get("status") == "pending":
                change = {"status": "cancelled", "cancelledAt": now}
                tx.update(ref, change)
                order.update(change)
            return order
        return self._run(step)

    # -- mail position -----------------------------------------------------
    def claim_check(self, now: datetime, min_gap_seconds: float):
        """
        None if Gmail was checked less than min_gap_seconds ago. Otherwise
        records that a check starts now and returns where to continue from.
        """
        def step(tx):
            ref = self._state()
            snap = ref.get(transaction=tx)
            state = (snap.to_dict() or {}) if snap.exists else {}
            last = state.get("lastCheckAt")
            if last is not None and 0 <= (now - last).total_seconds() < min_gap_seconds:
                return None
            tx.set(ref, {"lastCheckAt": now}, merge=True)
            return {"uidValidity": state.get("uidValidity"), "lastUid": state.get("lastUid") or 0}
        return self._run(step)

    def save_position(self, validity: int, last_uid: int) -> None:
        def step(tx):
            ref = self._state()
            snap = ref.get(transaction=tx)
            state = (snap.to_dict() or {}) if snap.exists else {}
            if state.get("uidValidity") == validity:
                last = max(int(state.get("lastUid") or 0), last_uid)
            else:
                last = last_uid
            tx.set(ref, {"uidValidity": validity, "lastUid": last}, merge=True)
        self._run(step)

    # -- payments ----------------------------------------------------------
    def record_rejected(self, mail: Mail, reason: str, now: datetime) -> str:
        ref = self.db.collection(PAYMENTS).document("gmail_" + mail.gmail_id)
        def step(tx):
            if ref.get(transaction=tx).exists:
                return "duplicate"
            tx.set(ref, {"status": "rejected", "reason": reason, "subject": mail.subject[:200],
                         "from": mail.sender, "receivedAt": mail.received, "recordedAt": now})
            return "rejected"
        return self._run(step)

    def record_payment(self, mail: Mail, parsed: dict, now: datetime) -> str:
        """
        Saves the payment once and, if it names one of our orders with the
        same amount, marks that order paid. Both happen together or not at all.
        Returns "matched", "duplicate" or "unmatched:<reason>".
        """
        payment_id = "gmail_" + mail.gmail_id
        pay_ref = self.db.collection(PAYMENTS).document(payment_id)
        amount = parsed.get("amount")
        named = parsed.get("orderId")
        order_id = (named or "").upper()
        base = {
            "amount": amount,
            "orderIdInMail": named,
            "payer": parsed.get("payer"),
            "subject": mail.subject[:200],
            "receivedAt": mail.received,
            "recordedAt": now,
            "gmailMessageId": mail.gmail_id,
        }

        def step(tx):
            if pay_ref.get(transaction=tx).exists:
                return "duplicate"
            reason = None
            if not named:
                reason = "no_order_id"
            elif not OUR_ORDER_ID.fullmatch(order_id):
                reason = "unknown_order"
            else:
                order_ref = self._order(order_id)
                snap = order_ref.get(transaction=tx)
                order = snap.to_dict() if snap.exists else None
                if order is None:
                    reason = "unknown_order"
                elif amount is None:
                    reason = "amount_not_found"
                elif order.get("amount") != amount:
                    reason = "amount_mismatch"
                elif order.get("status") == "paid":
                    reason = "order_already_paid"
                elif order.get("status") not in ("pending", "expired", "cancelled"):
                    reason = "order_not_payable"
                else:
                    tx.set(pay_ref, {**base, "status": "matched", "orderId": order_id,
                                     "userId": order.get("userId")})
                    tx.update(order_ref, {
                        "status": "paid",
                        "paidAt": mail.received,
                        "paidAmount": amount,
                        "paymentId": payment_id,
                        "paidLate": order.get("status") != "pending",
                        "statusBeforePaid": order.get("status"),
                    })
                    plan = order.get("plan")
                    if isinstance(plan, dict) and order.get("userId"):
                        # The plan starts with the payment, in the same step.
                        tx.set(self.db.collection(MEMBERSHIPS).document(order["userId"]), {
                            **plan,
                            "paid": amount,
                            "startedAt": mail.received,
                            "endsAt": add_month(mail.received),
                            "orderId": order_id,
                            "updatedAt": now,
                        })
                    return "matched"
            tx.set(pay_ref, {**base, "status": "unmatched", "reason": reason})
            return "unmatched:" + reason
        return self._run(step)


_store = None
_firebase_app = None


def firebase_app():
    global _firebase_app
    if _firebase_app is None:
        import firebase_admin
        from firebase_admin import credentials
        raw = os.environ.get("FIREBASE_SERVICE_ACCOUNT", "").strip()
        if raw:
            try:
                info = json.loads(raw)
            except ValueError:
                raise Problem(503, "not_configured",
                              "FIREBASE_SERVICE_ACCOUNT is not the content of the key file.")
            credential = credentials.Certificate(info)
        else:
            credential = credentials.Certificate(_key_file())
        _firebase_app = firebase_admin.initialize_app(credential)
    return _firebase_app


def _key_file() -> str:
    """The key file: the one named in FIREBASE_KEY_FILE, or the only one found
    in this file's folder or the folder above it."""
    here = os.path.dirname(os.path.abspath(__file__))
    folders = [here, os.path.dirname(here)]
    named = setting("FIREBASE_KEY_FILE")
    if named:
        if os.path.isabs(named):
            return named
        for folder in folders:
            if os.path.exists(os.path.join(folder, named)):
                return os.path.join(folder, named)
        raise Problem(503, "not_configured", f"FIREBASE_KEY_FILE: {named} was not found.")
    found = [path for folder in folders
             for pattern in ("*firebase-adminsdk*.json", "service-account*.json")
             for path in glob.glob(os.path.join(folder, pattern))]
    if len(found) != 1:
        raise Problem(503, "not_configured",
                      "Set FIREBASE_SERVICE_ACCOUNT (Vercel) or FIREBASE_KEY_FILE (your PC).")
    return found[0]


def get_store() -> Store:
    global _store
    if _store is None:
        from firebase_admin import firestore
        _store = Store(firestore.client(firebase_app()))
    return _store


def verify_user(id_token: str) -> str:
    """The Firebase user ID for a valid ID token. Raises Problem(401) otherwise."""
    from firebase_admin import auth
    app = firebase_app()
    try:
        return auth.verify_id_token(id_token, app=app)["uid"]
    except Problem:
        raise
    except Exception:
        raise Problem(401, "not_signed_in", "The login has expired or is not valid.")


# ---------------------------------------------------------------------------
# The jobs
# ---------------------------------------------------------------------------
def check_mail(store, now: datetime, min_gap_seconds: float = None) -> dict:
    """Reads new Paytm mails and records each one. Safe to call at any time."""
    gap = MIN_CHECK_GAP_SECONDS if min_gap_seconds is None else min_gap_seconds
    cursor = store.claim_check(now, gap)
    if cursor is None:
        return {"ran": False}

    mails, validity, done_up_to = fetch_new_mails(cursor, now)
    summary = {"ran": True, "mails": len(mails), "matched": 0, "unmatched": 0,
               "ignored": 0, "duplicate": 0}
    try:
        for mail in mails:
            outcome = process_mail(store, mail, now)
            key = outcome.split(":")[0]
            summary[key if key in summary else "ignored"] += 1
            done_up_to = max(done_up_to, mail.uid)
    finally:
        # A mail that failed is not passed over: it is tried again next time.
        if done_up_to:
            store.save_position(validity, done_up_to)
    return summary


def process_mail(store, mail: Mail, now: datetime) -> str:
    if mail.sender != setting("PAYTM_SENDER").lower():
        return "ignored"
    parsed = parse_payment(mail.subject, mail.body)
    if parsed is None:
        return "ignored"                       # some other mail from Paytm
    if not dkim_passes(mail.auth_results, DKIM_DOMAIN):
        store.record_rejected(mail, "not_signed_by_paytm", now)
        return "ignored"
    return store.record_payment(mail, parsed, now)


def create_order(store, user_id: str, request: dict, now: datetime) -> dict:
    if not setting("UPI_QR_BASE"):
        raise Problem(503, "not_configured", "UPI_QR_BASE is not set.")

    plan_id = request.get("productId")
    plan = (store.get_plan(plan_id)
            if isinstance(plan_id, str) and re.fullmatch(r"[A-Za-z0-9_-]{1,40}", plan_id)
            else None)
    if plan is None:
        raise Problem(400, "unknown_plan", "productId is missing or is not a plan.")
    if plan.get("active") is False:
        raise Problem(400, "plan_not_available", "This plan is not sold now.")
    # The price is ours, whatever the app sent.
    amount = plan_price(plan, now)
    if amount is None or not MIN_AMOUNT <= amount <= MAX_AMOUNT:
        raise Problem(503, "not_configured", f"Plan {plan_id} has no valid price.")

    if store.open_orders(user_id, now) >= MAX_PENDING_PER_USER:
        raise Problem(429, "too_many_open_orders",
                      "Finish or wait out the open payments before starting another.")

    expires = now + timedelta(seconds=ORDER_TTL_SECONDS)
    order = {"userId": user_id, "status": "pending", "amount": amount,
             "productId": plan_id, "createdAt": now, "expiresAt": expires,
             # The terms as sold, so later changes to the plan don't touch this order.
             "plan": {"planId": plan_id,
                      "rewardPercent": _whole(plan.get("rewardPercent")) or 100,
                      "earnLimit": _whole(plan.get("price")) * 2}}
    for _ in range(5):
        order_id = new_order_id(now)
        if store.create_order(order_id, order):
            break
    else:
        raise Problem(500, "try_again", "Could not make an order ID.")

    return {"orderId": order_id, **describe(order, now), "upi": upi_link(amount, order_id)}


def _whole(value):
    """The value as a whole number, or None (True and 4.5 are not whole numbers)."""
    if isinstance(value, bool):
        return None
    if isinstance(value, int):
        return value
    if isinstance(value, float) and value.is_integer():
        return int(value)
    return None


def _when(value):
    """A Firestore time, or a text like 2027-01-01T00:00:00+05:30, as a datetime."""
    if isinstance(value, datetime):
        return value if value.tzinfo else value.replace(tzinfo=timezone.utc)
    if isinstance(value, str) and value.strip():
        try:
            parsed = datetime.fromisoformat(value.strip().replace("Z", "+00:00"))
        except ValueError:
            return None
        return parsed if parsed.tzinfo else parsed.replace(tzinfo=PLAN_TZ)
    return None


def plan_price(plan: dict, now: datetime):
    """
    What the plan costs now, in whole rupees: the full price, or less during
    its offer. Half a rupee goes up (50% of 49 is 25), as in the app.
    """
    price = _whole(plan.get("price"))
    if price is None:
        return None
    percent = _whole(plan.get("offerPercent")) or 0
    until = _when(plan.get("offerUntil"))
    if 0 < percent < 100 and until is not None and now < until:
        return (price * (100 - percent) + 50) // 100
    return price


def add_month(start: datetime) -> datetime:
    """The same day and time next month in India, or that month's last day if shorter."""
    local = start.astimezone(PLAN_TZ)
    year, month = (local.year + 1, 1) if local.month == 12 else (local.year, local.month + 1)
    first_of_following = datetime(year + (month == 12), month % 12 + 1, 1)
    last_day = (first_of_following - timedelta(days=1)).day
    return local.replace(year=year, month=month, day=min(local.day, last_day)).astimezone(timezone.utc)


def cancel_order(store, user_id: str, order_id, now: datetime) -> dict:
    order_id = order_id.strip().upper() if isinstance(order_id, str) else ""
    order = (store.cancel_order(order_id, user_id, now)
             if OUR_ORDER_ID.fullmatch(order_id) else None)
    if order is None:
        raise Problem(404, "no_such_order", "No such order.")
    return {"orderId": order_id, **describe(order, now)}


def order_status(store, user_id: str, order_id: str, now: datetime) -> dict:
    order_id = order_id.strip().upper()
    order = (store.claim_poll(order_id, user_id, now, MIN_POLL_GAP_SECONDS)
             if OUR_ORDER_ID.fullmatch(order_id) else None)
    if order is None:
        raise Problem(404, "no_such_order", "No such order.")
    if not isinstance(order, dict):             # asked again too soon
        wait = max(1, math.ceil(order))
        raise Problem(429, "too_soon", f"Ask again in {wait} seconds.",
                      retryAfterSeconds=wait)

    mail_check = "not_needed"
    expires = order.get("expiresAt") or now
    waiting = (order.get("status") == "pending"
               or (order.get("status") == "expired"
                   and now < expires + timedelta(seconds=LATE_CHECK_SECONDS)))
    if waiting:
        try:
            mail_check = "done" if check_mail(store, now)["ran"] else "recent"
        except Exception as e:                  # Gmail down: the app just asks again
            print(f"mail check failed: {type(e).__name__}: {e}", file=sys.stderr)
            mail_check = "failed"
        order = store.get_order(order_id) or order
        if (order.get("status") == "pending"
                and now >= expires + timedelta(seconds=EXPIRE_GRACE_SECONDS)):
            order = store.expire_order(order_id, now) or order

    return {"orderId": order_id, **describe(order, now), "mailCheck": mail_check}


def describe(order: dict, now: datetime) -> dict:
    expires = order.get("expiresAt")
    out = {
        "status": order.get("status"),
        "amount": order.get("amount"),
        "productId": order.get("productId"),
        "expiresAt": _iso(expires),
        "secondsLeft": max(0, int((expires - now).total_seconds())) if expires else 0,
        "pollSeconds": POLL_SECONDS,
    }
    if order.get("status") == "paid":
        out["paidAt"] = _iso(order.get("paidAt"))
        out["paidAmount"] = order.get("paidAmount")
    return out


def _iso(when):
    return when.astimezone(timezone.utc).isoformat() if when else None


def new_order_id(now: datetime) -> str:
    """Capital letters and digits only, e.g. ORD261216K7Q2M9XB4T."""
    letters = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    return "ORD" + now.strftime("%y%m%d") + "".join(secrets.choice(letters) for _ in range(10))


def upi_link(rupees_due: int, order_id: str) -> str:
    """The shop's QR text with this order's amount and ID added."""
    amount = f"{rupees_due}.00"
    # Keep the QR's own fields exactly as they are; only the amount, currency
    # and order ID are ours.
    start, _, fields = setting("UPI_QR_BASE").partition("?")
    kept = [f for f in fields.split("&")
            if f and f.split("=", 1)[0].lower() not in ("am", "cu", "tr")]
    return (start + "?" + "&".join(kept).replace(" ", "%20")
            + f"&am={amount}&cu=INR&tr={order_id}")


# ---------------------------------------------------------------------------
# HTTP (the shape Vercel expects)
# ---------------------------------------------------------------------------
class handler(BaseHTTPRequestHandler):
    def do_OPTIONS(self):
        self._send(204, None)

    def do_GET(self):
        self._answer(self._get)

    def do_POST(self):
        self._answer(self._post)

    def _get(self):
        query = parse_qs(urlparse(self.path).query)
        if "sweep" in query:
            expected = setting("SWEEP_KEY")
            if not expected:
                raise Problem(503, "not_configured", "SWEEP_KEY is not set.")
            given = self.headers.get("X-Sweep-Key") or (query.get("key") or [""])[0]
            if not hmac.compare_digest(given.encode(), expected.encode()):
                raise Problem(403, "forbidden", "Wrong or missing key.")
            return 200, check_mail(get_store(), now_utc())

        order_id = (query.get("orderId") or [""])[0]
        if not order_id:
            raise Problem(400, "missing_order_id", "Add ?orderId=...")
        user_id = self._user()
        return 200, order_status(get_store(), user_id, order_id, now_utc())

    def _post(self):
        user_id = self._user()
        length = int(self.headers.get("Content-Length") or 0)
        if length > 4096:
            raise Problem(413, "too_large", "The request is too large.")
        try:
            request = json.loads(self.rfile.read(length) or b"{}")
        except ValueError:
            raise Problem(400, "bad_json", "The body must be JSON.")
        if not isinstance(request, dict):
            raise Problem(400, "bad_json", "The body must be a JSON object.")
        if "cancelOrderId" in request:
            return 200, cancel_order(get_store(), user_id, request["cancelOrderId"], now_utc())
        return 201, create_order(get_store(), user_id, request, now_utc())

    def _user(self) -> str:
        header = self.headers.get("Authorization") or ""
        if not header.lower().startswith("bearer ") or not header[7:].strip():
            raise Problem(401, "not_signed_in", "Send the Firebase ID token in the "
                                                "Authorization header.")
        return verify_user(header[7:].strip())

    def _answer(self, job):
        try:
            status, payload = job()
            self._send(status, {"ok": True, **payload})
        except Problem as p:
            self._send(p.status, {"ok": False, "error": p.code, "message": str(p), **p.extra})
        except Exception as e:
            print(f"request failed: {type(e).__name__}: {e}", file=sys.stderr)
            self._send(500, {"ok": False, "error": "server_error",
                             "message": "Something went wrong. Try again."})

    def _send(self, status: int, payload) -> None:
        body = b"" if payload is None else json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        origin = setting("CORS_ORIGIN")
        if origin:
            self.send_header("Access-Control-Allow-Origin", origin)
            self.send_header("Access-Control-Allow-Headers", "Authorization, Content-Type")
            self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
            self.send_header("Access-Control-Max-Age", "86400")
            self.send_header("Vary", "Origin")
        if body:
            self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)


# ---------------------------------------------------------------------------
# Local use
# ---------------------------------------------------------------------------
def _load_env_file(path: str) -> None:
    if not os.path.exists(path):
        return
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line and not line.startswith("#") and "=" in line:
                name, value = line.split("=", 1)
                os.environ.setdefault(name.strip(), value.strip().strip('"').strip("'"))


def load_env() -> None:
    """Reads the .env file next to this file, then the one in the folder above."""
    here = os.path.dirname(os.path.abspath(__file__))
    _load_env_file(os.path.join(here, ".env"))
    _load_env_file(os.path.join(here, "..", ".env"))


def main() -> None:
    load_env()
    args = sys.argv[1:]
    usage = ("python mojpay.py sweep\n"
             "python mojpay.py status <orderId>")
    try:
        if args[:1] == ["sweep"]:
            result = check_mail(get_store(), now_utc(), min_gap_seconds=0)
        elif args[:1] == ["status"] and len(args) == 2:
            order = get_store().get_order(args[1].upper())
            result = describe(order, now_utc()) if order else {"error": "no such order"}
        else:
            sys.exit(usage)
    except Problem as p:
        sys.exit(f"{p.code}: {p}")
    print(json.dumps(result, indent=2, ensure_ascii=False, default=str))


if __name__ == "__main__":
    main()
