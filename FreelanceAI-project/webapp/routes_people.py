from flask import render_template, request, url_for, abort
from db import query, query_one, execute
from helpers import (LEVELS, role_required, current, deny, safe, field)
from routes_auth import COUNTRIES

def register(app):

    @app.route("/freelancers")
    @role_required("Admin", "Manager", "Client")
    def freelancers():
        skill = request.args.get("skill", "")
        level = request.args.get("level", "Beginner")
        if skill:
            rows = query("EXEC sp_FindFreelancersBySkill ?,?", (skill, level))
        else:
            rows = query("""SELECT FreelancerID, FreelancerName, Country, ProposalsSent, ProjectsAssigned,
                                   ProjectsCompleted, TotalEarned, AvgRating
                            FROM vw_FreelancerProjectSummary ORDER BY FreelancerName""")
        return render_template("freelancers.html", title="Freelancers", rows=rows, skill=skill, level=level,
                               skills=query("SELECT SkillName FROM AISkill ORDER BY SkillName"), levels=LEVELS)

    @app.route("/freelancers/<int:fid>")
    @role_required("Freelancer", "Client", "Admin", "Manager")
    def freelancer_detail(fid):
        f = query_one("SELECT *, dbo.fn_FreelancerAvgRating(FreelancerID) AS AvgRating "
                      "FROM Freelancer WHERE FreelancerID=?", (fid,))
        if not f:
            abort(404)
        role, uid = current()
        own = role == "Freelancer" and uid == fid
        skills = query("""SELECT s.SkillID, s.SkillName, s.Category, fs.ProficiencyLevel, fs.YearsExperience
                          FROM FreelancerSkill fs JOIN AISkill s ON s.SkillID=fs.SkillID
                          WHERE fs.FreelancerID=? ORDER BY s.SkillName""", (fid,))
        services = query("""SELECT s.ServiceID, s.ServiceName, fv.ServiceRate, fv.DeliveryDays
                            FROM FreelancerService fv JOIN AIService s ON s.ServiceID=fv.ServiceID
                            WHERE fv.FreelancerID=? ORDER BY s.ServiceName""", (fid,))
        reviews = query("""SELECT pr.Title, r.Rating, r.Comment, r.ReviewDate
                           FROM Review r
                           JOIN Assignment a ON a.AssignmentID = r.AssignmentID
                           JOIN Proposal p   ON p.ProposalID = a.ProposalID
                           JOIN Project pr   ON pr.ProjectID = p.ProjectID
                           WHERE p.FreelancerID=? AND r.ReviewerType='Client'
                           ORDER BY r.ReviewDate DESC""", (fid,))
        summary = query_one("SELECT * FROM vw_FreelancerProjectSummary WHERE FreelancerID=?", (fid,))
        proposals = []
        if own or role == "Admin":
            proposals = query("SELECT ProposalID, ProjectID, Title, BidAmount, DeliveryDays, Status "
                              "FROM vw_ProposalOverview WHERE FreelancerID=? ORDER BY ProposalID DESC", (fid,))
        return render_template(
            "freelancer.html", title=f["FirstName"] + " " + f["LastName"], f=f, own=own, skills=skills,
            services=services, reviews=reviews, summary=summary, proposals=proposals, levels=LEVELS,
            all_skills=query("SELECT SkillID, SkillName FROM AISkill ORDER BY SkillName") if own else [],
            all_services=query("SELECT ServiceID, ServiceName FROM AIService ORDER BY ServiceName") if own else [])

    @app.route("/freelancers/<int:fid>/edit", methods=["GET", "POST"])
    @role_required("Freelancer", "Admin")
    def freelancer_edit(fid):
        role, uid = current()
        if role == "Freelancer" and uid != fid:
            return deny("You can only edit your own profile.")
        f = query_one("SELECT * FROM Freelancer WHERE FreelancerID=?", (fid,))
        if not f:
            abort(404)
        back = url_for("freelancer_detail", fid=fid)
        if request.method == "POST":
            x = request.form
            return safe(lambda: execute(
                "UPDATE Freelancer SET FirstName=?, LastName=?, Email=?, Phone=?, Country=?, HourlyRate=?, Bio=? "
                "WHERE FreelancerID=?",
                (x["first"], x["last"], x["email"], x["phone"] or None, x["country"],
                 x["rate"] or None, x["bio"] or None, fid)), "Profile updated.", back)
        fields = [field("first", "First name", required=True, value=f["FirstName"]),
                  field("last", "Last name", required=True, value=f["LastName"]),
                  field("email", "Email", "email", required=True, value=f["Email"]),
                  field("phone", "Phone", value=f["Phone"]),
                  field("country", "Country", "select", options=[(c,c) for c in COUNTRIES], required=True, value=f["Country"]),
                  field("rate", "Hourly rate (USD)", "number", step="0.01", min="0.01", value=f["HourlyRate"]),
                  field("bio", "Short bio", "textarea", value=f["Bio"])]
        return render_template("form.html", title="Edit freelancer profile", fields=fields, back=back)

    def _own_freelancer(fid):
        role, uid = current()
        return role == "Freelancer" and uid == fid

    @app.route("/freelancers/<int:fid>/skill", methods=["POST"])
    @role_required("Freelancer")
    def freelancer_add_skill(fid):
        if not _own_freelancer(fid):
            return deny("You can only change your own skills.")
        x = request.form
        return safe(lambda: execute(
            "INSERT INTO FreelancerSkill (FreelancerID, SkillID, ProficiencyLevel, YearsExperience) VALUES (?,?,?,?)",
            (fid, x["skill"], x["level"], x["years"])), "Skill added.", url_for("freelancer_detail", fid=fid))

    @app.route("/freelancers/<int:fid>/skill/<int:sid>/delete", methods=["POST"])
    @role_required("Freelancer")
    def freelancer_delete_skill(fid, sid):
        if not _own_freelancer(fid):
            return deny("You can only change your own skills.")
        return safe(lambda: execute("DELETE FROM FreelancerSkill WHERE FreelancerID=? AND SkillID=?", (fid, sid)),
                    "Skill removed.", url_for("freelancer_detail", fid=fid))

    @app.route("/freelancers/<int:fid>/service", methods=["POST"])
    @role_required("Freelancer")
    def freelancer_add_service(fid):
        if not _own_freelancer(fid):
            return deny("You can only change your own services.")
        x = request.form
        return safe(lambda: execute(
            "INSERT INTO FreelancerService (FreelancerID, ServiceID, ServiceRate, DeliveryDays) VALUES (?,?,?,?)",
            (fid, x["service"], x["rate"], x["days"])), "Service added.", url_for("freelancer_detail", fid=fid))

    @app.route("/freelancers/<int:fid>/service/<int:sid>/delete", methods=["POST"])
    @role_required("Freelancer")
    def freelancer_delete_service(fid, sid):
        if not _own_freelancer(fid):
            return deny("You can only change your own services.")
        return safe(lambda: execute("DELETE FROM FreelancerService WHERE FreelancerID=? AND ServiceID=?", (fid, sid)),
                    "Service removed.", url_for("freelancer_detail", fid=fid))

    @app.route("/clients")
    @role_required("Admin", "Manager")
    def clients():
        rows = query("""SELECT ClientID, ClientName, Organization, ProjectsPosted, OpenProjects,
                               CompletedProjects, TotalBudget
                        FROM vw_ClientProjectSummary ORDER BY ClientName""")
        return render_template("list.html", title="Clients", rows=rows, add_url=url_for("client_new"),
                               add_label="Register client", link_col="ClientName", link_id="ClientID",
                               link_endpoint="client_detail", link_param="cid")

    @app.route("/clients/<int:cid>")
    @role_required("Freelancer", "Client", "Admin", "Manager")
    def client_detail(cid):
        c = query_one("SELECT * FROM Client WHERE ClientID=?", (cid,))
        if not c:
            abort(404)
        role, uid = current()
        own = role == "Client" and uid == cid
        summary = query_one("SELECT * FROM vw_ClientProjectSummary WHERE ClientID=?", (cid,))
        projects = query("""SELECT ProjectID, Title, Budget, Deadline, Status FROM Project
                            WHERE ClientID=? ORDER BY ProjectID DESC""", (cid,))
        reviews = query("""SELECT pr.Title, r.Rating, r.Comment, r.ReviewDate
                           FROM Review r
                           JOIN Assignment a ON a.AssignmentID = r.AssignmentID
                           JOIN Proposal p   ON p.ProposalID = a.ProposalID
                           JOIN Project pr   ON pr.ProjectID = p.ProjectID
                           WHERE pr.ClientID=? AND r.ReviewerType='Freelancer'
                           ORDER BY r.ReviewDate DESC""", (cid,))
        avg = query_one("""SELECT ISNULL(AVG(CAST(r.Rating AS DECIMAL(5,2))), 0) AS AvgRating
                           FROM Review r
                           JOIN Assignment a ON a.AssignmentID = r.AssignmentID
                           JOIN Proposal p   ON p.ProposalID = a.ProposalID
                           JOIN Project pr   ON pr.ProjectID = p.ProjectID
                           WHERE pr.ClientID=? AND r.ReviewerType='Freelancer'""", (cid,))
        return render_template("client.html", title=c["ClientName"], c=c, own=own, summary=summary,
                               projects=projects, reviews=reviews, avg=avg["AvgRating"],
                               show_contact=own or role in ("Admin", "Manager"))

    @app.route("/clients/<int:cid>/edit", methods=["GET", "POST"])
    @role_required("Client", "Admin")
    def client_edit(cid):
        role, uid = current()
        if role == "Client" and uid != cid:
            return deny("You can only edit your own profile.")
        c = query_one("SELECT * FROM Client WHERE ClientID=?", (cid,))
        if not c:
            abort(404)
        back = url_for("client_detail", cid=cid)
        if request.method == "POST":
            x = request.form
            return safe(lambda: execute(
                "UPDATE Client SET ClientName=?, OrganizationName=?, Email=?, Phone=?, Country=? WHERE ClientID=?",
                (x["name"], x["org"] or None, x["email"], x["phone"] or None, x["country"], cid)),
                "Profile updated.", back)
        fields = [field("name", "Client name", required=True, value=c["ClientName"]),
                  field("org", "Organization (leave empty for individuals)", value=c["OrganizationName"]),
                  field("email", "Email", "email", required=True, value=c["Email"]),
                  field("phone", "Phone", value=c["Phone"]),
                  field("country", "Country", "select", options=[(x,x) for x in COUNTRIES], required=True, value=c["Country"])]
        return render_template("form.html", title="Edit client profile", fields=fields, back=back)
