from functools import wraps
from decimal import Decimal
import pyodbc
from flask import session, flash, redirect, url_for
from db import query_one, clean_error

LEVELS = ["Beginner", "Intermediate", "Expert"]
STATUS = ["Active", "Suspended", "Inactive"]
METHODS = ["Card", "Bank Transfer", "PayPal"]
ROLES = ["Freelancer", "Client", "Admin", "Manager"]

HOME = {"Freelancer": "personal_dashboard", "Client": "personal_dashboard", "Admin": "dashboard", "Manager": "dashboard"}

def current():
    return session.get("role"), session.get("uid")

def role_required(*roles):
    def decorator(fn):
        @wraps(fn)
        def wrapper(*args, **kwargs):
            role, _ = current()
            if not role:
                flash("Please log in first.", "error")
                return redirect(url_for("login"))
            if role not in roles:
                flash("You do not have access to that page.", "error")
                return redirect(url_for("home"))
            return fn(*args, **kwargs)
        return wrapper
    return decorator

def deny(message="You are not allowed to do that."):
    flash(message, "error")
    return redirect(url_for("home"))

def safe(action, ok_msg, redirect_to):
    try:
        action()
        flash(ok_msg, "ok")
    except pyodbc.Error as e:
        flash(clean_error(e), "error")
    return redirect(redirect_to)

def field(name, label, type="text", **kw):
    f = dict(name=name, label=label, type=type, value=None, required=False, step=None, min=None, options=[])
    f.update(kw)
    return f

def num(value):
    return float(value) if isinstance(value, Decimal) else value

def project_owner(pid):
    row = query_one("SELECT ClientID FROM Project WHERE ProjectID=?", (pid,))
    return row["ClientID"] if row else None

def is_my_project(pid):
    role, uid = current()
    return role == "Client" and project_owner(pid) == uid

def get_assignment(aid):
    return query_one("SELECT * FROM vw_ProjectPaymentSummary WHERE AssignmentID=?", (aid,))

def can_see_assignment(a):
    role, uid = current()
    return bool(a) and (role in ("Admin", "Manager")
                        or (role == "Freelancer" and a["FreelancerID"] == uid)
                        or (role == "Client" and a["ClientID"] == uid))
