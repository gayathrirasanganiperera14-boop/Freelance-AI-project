from datetime import date
import pyodbc
from flask import render_template, request, redirect, url_for, abort, flash
from db import query, query_one, execute, execute_returning, clean_error
from helpers import LEVELS, role_required, current, deny, safe, field, is_my_project

PROJECT_STATUSES = ["Open", "Assigned", "In Progress", "Completed", "Cancelled"]
ALL_ROLES = ("Freelancer", "Client", "Admin", "Manager")

def register(app):

    @app.route("/projects")
    @role_required(*ALL_ROLES)
    def projects():
        role, uid = current()
        status = request.args.get("status", "Open" if role == "Freelancer" else "all")
        where, params = [], []
        if role == "Client":
            where.append("pr.ClientID=?")
            params.append(uid)
        if status != "all":
            where.append("pr.Status=?")
            params.append(status)
        sql = """SELECT pr.ProjectID, pr.Title, c.ClientName, s.ServiceName, pr.Budget, pr.Deadline, pr.Status
                 FROM Project pr JOIN Client c ON c.ClientID=pr.ClientID
                 JOIN AIService s ON s.ServiceID=pr.ServiceID"""
        if where:
            sql += " WHERE " + " AND ".join(where)
        rows = query(sql + " ORDER BY pr.ProjectID DESC", tuple(params))
        title = {"Client": "My projects", "Freelancer": "Available projects"}.get(role, "Projects")
        return render_template("list.html", title=title, rows=rows, link_col="Title", link_id="ProjectID",
                               link_endpoint="project_detail", link_param="pid",
                               add_url=url_for("project_new") if role == "Client" else None,
                               add_label="Post a project", filters=PROJECT_STATUSES, filter_endpoint="projects",
                               current=status)

    @app.route("/projects/new", methods=["GET", "POST"])
    @role_required("Client")
    def project_new():
        _, uid = current()
        services = query("SELECT ServiceID, ServiceName FROM AIService ORDER BY ServiceName")
        all_skills = query("SELECT SkillID, SkillName, Category FROM AISkill ORDER BY Category, SkillName")
        if request.method == "POST":
            f = request.form
            if not f.getlist("skills"):
                flash("Please pick at least one skill that the project needs.", "error")
                return render_template("project_new.html", title="Post a project", services=services,
                                       skills=all_skills, back=url_for("projects"), today=date.today().isoformat())
            try:
                new_id = execute_returning(
                    """DECLARE @id INT;
                       EXEC sp_RegisterProject ?,?,?,?,?,?,?, @NewProjectID=@id OUTPUT;
                       SELECT @id AS NewID;""",
                    (uid, f["service"], f["title"], f["desc"] or None, f["requirements"] or None, f["budget"], f["deadline"]))
                for skill_id in f.getlist("skills"):
                    level = f.get("level_" + skill_id, "Beginner")
                    execute("INSERT INTO ProjectSkill (ProjectID, SkillID, RequiredLevel) VALUES (?,?,?)",
                            (new_id, skill_id, level))
                flash("Your project is live. Freelancers can now send proposals.", "ok")
                return redirect(url_for("project_detail", pid=new_id))
            except pyodbc.Error as e:
                flash(clean_error(e), "error")
        return render_template("project_new.html", title="Post a project", services=services,
                               skills=all_skills, back=url_for("projects"), today=date.today().isoformat())

    @app.route("/projects/<int:pid>")
    @role_required(*ALL_ROLES)
    def project_detail(pid):
        p = query_one("""SELECT pr.*, c.ClientName, s.ServiceName FROM Project pr
                         JOIN Client c ON c.ClientID=pr.ClientID JOIN AIService s ON s.ServiceID=pr.ServiceID
                         WHERE pr.ProjectID=?""", (pid,))
        if not p:
            abort(404)
        role, uid = current()
        owner = role == "Client" and p["ClientID"] == uid
        skills = query("""SELECT s.SkillID, s.SkillName, ps.RequiredLevel FROM ProjectSkill ps
                          JOIN AISkill s ON s.SkillID=ps.SkillID WHERE ps.ProjectID=? ORDER BY s.SkillName""", (pid,))
        proposals, my_proposal = [], None
        if owner or role in ("Admin", "Manager"):
            proposals = query("""SELECT ProposalID, FreelancerID, FreelancerName, BidAmount, DeliveryDays, CoverLetter,
                                        Status, dbo.fn_FreelancerAvgRating(FreelancerID) AS AvgRating
                                 FROM vw_ProposalOverview WHERE ProjectID=? ORDER BY BidAmount""", (pid,))
        elif role == "Freelancer":
            my_proposal = query_one("""SELECT ProposalID, BidAmount, DeliveryDays, CoverLetter, Status
                                       FROM vw_ProposalOverview WHERE ProjectID=? AND FreelancerID=?""", (pid, uid))
        assignment = query_one("""SELECT a.AssignmentID, p.FreelancerID FROM Assignment a
                                  JOIN Proposal p ON p.ProposalID=a.ProposalID WHERE p.ProjectID=?""", (pid,))
        can_see_assignment = bool(assignment) and (role in ("Admin", "Manager") or owner or
                                                   (role == "Freelancer" and assignment["FreelancerID"] == uid))
        return render_template(
            "project.html", title=p["Title"], p=p, owner=owner, skills=skills, proposals=proposals,
            my_proposal=my_proposal, assignment=assignment if can_see_assignment else None, levels=LEVELS,
            all_skills=query("SELECT SkillID, SkillName FROM AISkill ORDER BY SkillName") if owner else [],
            can_propose=role == "Freelancer" and p["Status"] == "Open" and my_proposal is None,
            can_cancel=(owner or role == "Admin") and p["Status"] in ("Open", "Assigned", "In Progress"))

    @app.route("/projects/<int:pid>/requirements", methods=["POST"])
    @role_required("Client")
    def project_update_requirements(pid):
        if not is_my_project(pid):
            return deny("You can only edit requirements for your own projects.")
        return safe(lambda: execute("UPDATE Project SET Requirements=? WHERE ProjectID=?",
                                   (request.form.get("requirements") or None, pid)),
                    "Project requirements updated.", url_for("project_detail", pid=pid))

    @app.route("/projects/<int:pid>/skill", methods=["POST"])
    @role_required("Client")
    def project_add_skill(pid):
        if not is_my_project(pid):
            return deny("You can only change your own projects.")
        f = request.form
        return safe(lambda: execute("INSERT INTO ProjectSkill (ProjectID, SkillID, RequiredLevel) VALUES (?,?,?)",
                                    (pid, f["skill"], f["level"])),
                    "Required skill added.", url_for("project_detail", pid=pid))

    @app.route("/projects/<int:pid>/skill/<int:sid>/delete", methods=["POST"])
    @role_required("Client")
    def project_remove_skill(pid, sid):
        if not is_my_project(pid):
            return deny("You can only change your own projects.")
        return safe(lambda: execute("DELETE FROM ProjectSkill WHERE ProjectID=? AND SkillID=?", (pid, sid)),
                    "Requirement removed.", url_for("project_detail", pid=pid))

    @app.route("/projects/<int:pid>/cancel", methods=["POST"])
    @role_required("Client", "Admin")
    def cancel_project(pid):
        role, uid = current()
        if role == "Client" and not is_my_project(pid):
            return deny("You can only cancel your own projects.")
        return safe(lambda: execute("EXEC sp_CancelProject ?,?", (pid, uid if role == "Client" else None)),
                    "Project cancelled.", url_for("project_detail", pid=pid))

    @app.route("/proposals")
    @role_required(*ALL_ROLES)
    def proposals():
        role, uid = current()
        sql = """SELECT ProposalID, ProjectID, Title, ClientName, FreelancerID, FreelancerName, BidAmount,
                        DeliveryDays, SubmittedDate, Status, ProjectStatus FROM vw_ProposalOverview"""
        if role == "Freelancer":
            rows = query(sql + " WHERE FreelancerID=? ORDER BY ProposalID DESC", (uid,))
            heading = "My proposals"
        elif role == "Client":
            rows = query(sql + " WHERE ClientID=? ORDER BY ProposalID DESC", (uid,))
            heading = "Proposals for my projects"
        else:
            rows = query(sql + " ORDER BY ProposalID DESC")
            heading = "All proposals"
        return render_template("proposals.html", title=heading, rows=rows)

    @app.route("/projects/<int:pid>/proposal", methods=["POST"])
    @role_required("Freelancer")
    def submit_proposal(pid):
        _, uid = current()
        f = request.form
        return safe(lambda: execute("EXEC sp_SubmitProposal ?,?,?,?,?",
                                    (pid, uid, f["bid"], f["days"], f["cover"] or None)),
                    "Proposal submitted.", url_for("project_detail", pid=pid))

    @app.route("/proposals/<int:prid>/withdraw", methods=["POST"])
    @role_required("Freelancer")
    def withdraw_proposal(prid):
        _, uid = current()
        return safe(lambda: execute("EXEC sp_WithdrawProposal ?,?", (prid, uid)),
                    "Proposal withdrawn.", url_for("proposals"))

    def _my_client_proposal(prid):
        _, uid = current()
        row = query_one("SELECT ProjectID, ClientID FROM vw_ProposalOverview WHERE ProposalID=?", (prid,))
        return row if row and row["ClientID"] == uid else None

    @app.route("/proposals/<int:prid>/accept", methods=["POST"])
    @role_required("Client")
    def accept_proposal(prid):
        row = _my_client_proposal(prid)
        if not row:
            return deny("You can only select freelancers for your own projects.")
        return safe(lambda: execute("EXEC sp_AssignFreelancer ?,?", (prid, date.today())),
                    "Freelancer selected. The project is now assigned.", url_for("project_detail", pid=row["ProjectID"]))

    @app.route("/proposals/<int:prid>/reject", methods=["POST"])
    @role_required("Client")
    def reject_proposal(prid):
        row = _my_client_proposal(prid)
        if not row:
            return deny("You can only reject proposals for your own projects.")
        _, uid = current()
        return safe(lambda: execute("EXEC sp_RejectProposal ?,?", (prid, uid)),
                    "Proposal rejected.", url_for("project_detail", pid=row["ProjectID"]))
