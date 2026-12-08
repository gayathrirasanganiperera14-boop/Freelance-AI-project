from flask import render_template, request, url_for, abort
from db import query, execute
from helpers import METHODS, role_required, current, deny, safe, get_assignment, can_see_assignment

ALL_ROLES = ("Freelancer", "Client", "Admin", "Manager")

def register(app):

    @app.route("/assignments")
    @role_required(*ALL_ROLES)
    def assignments():
        role, uid = current()
        sql = """SELECT s.AssignmentID, s.Title, s.ClientName, s.FreelancerName, s.AgreedAmount, s.AmountPaid,
                        s.Outstanding, s.AssignmentStatus, ISNULL(t.ProgressPercent,0) AS ProgressPercent,
                        CASE WHEN EXISTS (SELECT 1 FROM Review r WHERE r.AssignmentID=s.AssignmentID AND r.ReviewerType='Client') THEN 1 ELSE 0 END AS ClientReviewExists,
                        CASE WHEN EXISTS (SELECT 1 FROM Review r WHERE r.AssignmentID=s.AssignmentID AND r.ReviewerType='Freelancer') THEN 1 ELSE 0 END AS FreelancerReviewExists
                 FROM vw_ProjectPaymentSummary s LEFT JOIN vw_AssignmentTracking t ON t.AssignmentID=s.AssignmentID"""
        if role == "Freelancer":
            rows, title = query(sql + " WHERE s.FreelancerID=? ORDER BY s.AssignmentID DESC", (uid,)), "My assignments"
        elif role == "Client":
            rows, title = query(sql + " WHERE s.ClientID=? ORDER BY s.AssignmentID DESC", (uid,)), "My assignments"
        else:
            rows, title = query(sql + " ORDER BY s.AssignmentID DESC"), "Assignments and payments"
        return render_template("assignments.html", title=title, rows=rows)

    @app.route("/assignments/<int:aid>")
    @role_required(*ALL_ROLES)
    def assignment_detail(aid):
        a = get_assignment(aid)
        if not a:
            abort(404)
        if not can_see_assignment(a):
            return deny("You can only open your own assignments.")
        role, _ = current()
        status = a["AssignmentStatus"]
        payments = query("SELECT * FROM Payment WHERE AssignmentID=? ORDER BY PaymentDate, PaymentID", (aid,))
        updates = query("SELECT * FROM ProjectUpdate WHERE AssignmentID=? ORDER BY CreatedAt, UpdateID", (aid,))
        tracking = query_one("SELECT * FROM vw_AssignmentTracking WHERE AssignmentID=?", (aid,))
        reviews = query("SELECT * FROM Review WHERE AssignmentID=? ORDER BY ReviewID", (aid,))
        complaints = query("""SELECT ComplaintID, RaisedByType, Subject, Details, Status, CreatedDate, Resolution
                              FROM Complaint WHERE AssignmentID=? ORDER BY ComplaintID DESC""", (aid,))
        my_type = {"Client": "Client", "Freelancer": "Freelancer"}.get(role)
        return render_template(
            "assignment.html", title=a["Title"], a=a, payments=payments, updates=updates, tracking=tracking, reviews=reviews, complaints=complaints,
            methods=METHODS,
            can_pay=role in ("Client", "Admin") and status == "Completed" and a["Outstanding"] > 0,
            can_progress=role == "Freelancer" and status == "In Progress",
            can_deliver=role == "Freelancer" and status == "In Progress",
            can_approve=role in ("Client", "Admin") and status == "Delivered",
            can_request_changes=role in ("Client", "Admin") and status == "Delivered",
            can_cancel=role in ("Client", "Admin") and status in ("In Progress", "Delivered"),
            can_review=bool(my_type) and status == "Completed" and not any(r["ReviewerType"] == my_type for r in reviews),
            my_type=my_type, can_complain=my_type is not None)

    def _party_check(aid, roles):
        a = get_assignment(aid)
        role, _ = current()
        if not a or not can_see_assignment(a) or role not in roles:
            return None, deny("You are not allowed to do that on this assignment.")
        return a, None

    @app.route("/assignments/<int:aid>/pay", methods=["POST"])
    @role_required("Client", "Admin")
    def pay(aid):
        a, err = _party_check(aid, ("Client", "Admin"))
        if err is not None:
            return err
        f = request.form
        return safe(lambda: execute("EXEC sp_RecordPayment ?,?,?,?", (aid, f["amount"], f["method"], f["status"])),
                    "Payment recorded.", url_for("assignment_detail", aid=aid))

    @app.route("/assignments/<int:aid>/status", methods=["POST"])
    @role_required("Freelancer", "Client", "Admin")
    def assignment_status(aid):
        a, err = _party_check(aid, ("Freelancer", "Client", "Admin"))
        if err is not None:
            return err
        role, _ = current()
        new = request.form["status"]
        if new not in ("Completed", "Cancelled") or (new == "Completed" and role not in ("Client", "Admin")) or (new == "Cancelled" and role not in ("Client", "Admin")):
            return deny("Only the client can approve delivered work. Freelancers must use Deliver work.")
        return safe(lambda: execute("EXEC sp_UpdateAssignmentStatus ?,?", (aid, new)),
                    "Assignment updated.", url_for("assignment_detail", aid=aid))

    @app.route("/assignments/<int:aid>/progress", methods=["POST"])
    @role_required("Freelancer")
    def assignment_progress(aid):
        a, err = _party_check(aid, ("Freelancer",))
        if err is not None:
            return err
        f = request.form
        return safe(lambda: execute("EXEC sp_PostProjectUpdate ?,?,?", (aid, f["progress"], f["message"])),
                    "Progress update posted.", url_for("assignment_detail", aid=aid))

    @app.route("/assignments/<int:aid>/deliver", methods=["POST"])
    @role_required("Freelancer")
    def assignment_deliver(aid):
        a, err = _party_check(aid, ("Freelancer",))
        if err is not None:
            return err
        f = request.form
        return safe(lambda: execute("EXEC sp_DeliverAssignment ?,?,?", (aid, f["message"], f.get("delivery_url") or None)),
                    "Work delivered to the client for approval.", url_for("assignment_detail", aid=aid))

    @app.route("/assignments/<int:aid>/request-changes", methods=["POST"])
    @role_required("Client")
    def assignment_request_changes(aid):
        a, err = _party_check(aid, ("Client",))
        if err is not None:
            return err
        return safe(lambda: execute("EXEC sp_RequestChanges ?,?", (aid, request.form["message"])),
                    "Changes requested. The assignment is back in progress.", url_for("assignment_detail", aid=aid))

    @app.route("/assignments/<int:aid>/review", methods=["POST"])
    @role_required("Freelancer", "Client")
    def review(aid):
        a, err = _party_check(aid, ("Freelancer", "Client"))
        if err is not None:
            return err
        role, _ = current()
        f = request.form
        return safe(lambda: execute("EXEC sp_AddReview ?,?,?,?", (aid, role, f["rating"], f["comment"] or None)),
                    "Review saved.", url_for("assignment_detail", aid=aid))

    @app.route("/assignments/<int:aid>/complaint", methods=["POST"])
    @role_required("Freelancer", "Client")
    def complaint_new(aid):
        a, err = _party_check(aid, ("Freelancer", "Client"))
        if err is not None:
            return err
        role, _ = current()
        f = request.form
        return safe(lambda: execute("EXEC sp_RaiseComplaint ?,?,?,?", (aid, role, f["subject"], f["details"] or None)),
                    "Complaint sent to the administrator.", url_for("assignment_detail", aid=aid))

    @app.route("/payments")
    @role_required(*ALL_ROLES)
    def payments():
        role, uid = current()
        sql = """SELECT PaymentID, AssignmentID, Title, ClientName, FreelancerName, Amount, PaymentDate,
                        PaymentMethod, PaymentStatus, Amount - dbo.fn_PlatformFee(Amount) AS FreelancerNet FROM vw_PaymentDetail"""
        if role == "Freelancer":
            rows, heading = query(sql + " WHERE FreelancerID=? ORDER BY PaymentDate DESC, PaymentID DESC", (uid,)), "My payments"
        elif role == "Client":
            rows, heading = query(sql + " WHERE ClientID=? ORDER BY PaymentDate DESC, PaymentID DESC", (uid,)), "Payments I made"
        else:
            rows, heading = query(sql + " ORDER BY PaymentDate DESC, PaymentID DESC"), "All payments"
        amount_key = "FreelancerNet" if role == "Freelancer" else "Amount"
        totals = {s: sum(r[amount_key] for r in rows if r["PaymentStatus"] == s)
                  for s in ("Completed", "Pending", "Failed", "Refunded")}
        return render_template("payments.html", title=heading, rows=rows, totals=totals)

    @app.route("/payments/<int:payid>/status", methods=["POST"])
    @role_required("Admin")
    def payment_status(payid):
        return safe(lambda: execute("EXEC sp_UpdatePaymentStatus ?,?", (payid, request.form["status"])),
                    "Payment status updated.", url_for("payments"))
