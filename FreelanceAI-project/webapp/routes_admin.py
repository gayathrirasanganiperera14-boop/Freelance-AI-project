from flask import render_template, request, url_for, abort
from db import query, query_one, execute
from helpers import STATUS, role_required, current, safe, field

ALL_ROLES = ("Freelancer", "Client", "Admin", "Manager")

def register(app):

    @app.route("/accounts")
    @role_required("Admin")
    def accounts():
        return render_template(
            "accounts.html", title="Manage accounts", statuses=STATUS,
            freelancers=query("""SELECT FreelancerID, FirstName+' '+LastName AS Name, Email, Country, AccountStatus
                                 FROM Freelancer ORDER BY FirstName"""),
            clients=query("""SELECT ClientID, ClientName, ISNULL(OrganizationName,'Individual') AS Organization,
                                    Email, Country, AccountStatus FROM Client ORDER BY ClientName"""),
            staff=query("SELECT StaffID, FullName, Email, Role, AccountStatus FROM Staff ORDER BY Role, FullName"))

    @app.route("/freelancers/<int:fid>/status", methods=["POST"])
    @role_required("Admin")
    def freelancer_status(fid):
        return safe(lambda: execute("UPDATE Freelancer SET AccountStatus=? WHERE FreelancerID=?",
                                    (request.form["status"], fid)), "Freelancer account status updated.",
                    url_for("accounts"))

    @app.route("/clients/<int:cid>/status", methods=["POST"])
    @role_required("Admin")
    def client_status(cid):
        return safe(lambda: execute("UPDATE Client SET AccountStatus=? WHERE ClientID=?",
                                    (request.form["status"], cid)), "Client account status updated.",
                    url_for("accounts"))

    @app.route("/catalog")
    @role_required(*ALL_ROLES)
    def catalog():
        skills = query("""SELECT s.SkillID, s.SkillName, s.Category, s.Description,
                                 (SELECT COUNT(*) FROM FreelancerSkill fs WHERE fs.SkillID = s.SkillID) AS Freelancers
                          FROM AISkill s ORDER BY s.Category, s.SkillName""")
        services = query("""SELECT s.ServiceID, s.ServiceName, s.Category, s.Description, s.BasePrice,
                                   r.TotalProjects, r.TotalBudget
                            FROM AIService s JOIN vw_ServiceReport r ON r.ServiceID = s.ServiceID
                            ORDER BY s.Category, s.ServiceName""")
        return render_template("catalog.html", title="Skills and services", skills=skills, services=services)

    @app.route("/catalog/skill", methods=["POST"])
    @role_required("Admin")
    def add_skill():
        f = request.form
        return safe(lambda: execute("INSERT INTO AISkill (SkillName, Category, Description) VALUES (?,?,?)",
                                    (f["name"], f["category"], f["desc"] or None)),
                    "Skill added.", url_for("catalog"))

    @app.route("/catalog/skill/<int:sid>/edit", methods=["GET", "POST"])
    @role_required("Admin")
    def edit_skill(sid):
        s = query_one("SELECT * FROM AISkill WHERE SkillID=?", (sid,))
        if not s:
            abort(404)
        if request.method == "POST":
            f = request.form
            return safe(lambda: execute("UPDATE AISkill SET SkillName=?, Category=?, Description=? WHERE SkillID=?",
                                        (f["name"], f["category"], f["desc"] or None, sid)),
                        "Skill updated.", url_for("catalog"))
        fields = [field("name", "Skill name", required=True, value=s["SkillName"]),
                  field("category", "Area, for example Computer Vision", required=True, value=s["Category"]),
                  field("desc", "Description", "textarea", value=s["Description"])]
        return render_template("form.html", title="Edit AI skill", fields=fields, back=url_for("catalog"))

    @app.route("/catalog/skill/<int:sid>/delete", methods=["POST"])
    @role_required("Admin")
    def delete_skill(sid):

        return safe(lambda: execute("DELETE FROM AISkill WHERE SkillID=?", (sid,)),
                    "Skill deleted.", url_for("catalog"))

    @app.route("/catalog/service", methods=["POST"])
    @role_required("Admin")
    def add_service():
        f = request.form
        return safe(lambda: execute(
            "INSERT INTO AIService (ServiceName, Category, Description, BasePrice) VALUES (?,?,?,?)",
            (f["name"], f["category"], f["desc"] or None, f["price"])), "Service added.", url_for("catalog"))

    @app.route("/catalog/service/<int:sid>/edit", methods=["GET", "POST"])
    @role_required("Admin")
    def edit_service(sid):
        s = query_one("SELECT * FROM AIService WHERE ServiceID=?", (sid,))
        if not s:
            abort(404)
        if request.method == "POST":
            f = request.form
            return safe(lambda: execute(
                "UPDATE AIService SET ServiceName=?, Category=?, Description=?, BasePrice=? WHERE ServiceID=?",
                (f["name"], f["category"], f["desc"] or None, f["price"], sid)),
                "Service updated.", url_for("catalog"))
        fields = [field("name", "Service name", required=True, value=s["ServiceName"]),
                  field("category", "Area", required=True, value=s["Category"]),
                  field("price", "Base price (USD)", "number", step="0.01", min="0", required=True, value=s["BasePrice"]),
                  field("desc", "Description", "textarea", value=s["Description"])]
        return render_template("form.html", title="Edit AI service", fields=fields, back=url_for("catalog"))

    @app.route("/catalog/service/<int:sid>/delete", methods=["POST"])
    @role_required("Admin")
    def delete_service(sid):
        return safe(lambda: execute("DELETE FROM AIService WHERE ServiceID=?", (sid,)),
                    "Service deleted.", url_for("catalog"))

    @app.route("/complaints")
    @role_required(*ALL_ROLES)
    def complaints():
        role, uid = current()
        sql = "SELECT * FROM vw_ComplaintOverview"
        if role == "Freelancer":
            rows = query(sql + " WHERE FreelancerID=? ORDER BY ComplaintID DESC", (uid,))
        elif role == "Client":
            rows = query(sql + " WHERE ClientID=? ORDER BY ComplaintID DESC", (uid,))
        else:
            rows = query(sql + " ORDER BY CASE Status WHEN 'Open' THEN 1 WHEN 'Under Review' THEN 2 ELSE 3 END, ComplaintID DESC")
        return render_template("complaints.html", title="Complaints and disputes", rows=rows)

    @app.route("/complaints/<int:cid>/update", methods=["POST"])
    @role_required("Admin")
    def complaint_update(cid):
        f = request.form
        return safe(lambda: execute("EXEC sp_ResolveComplaint ?,?,?", (cid, f["status"], f["resolution"] or None)),
                    "Complaint updated.", url_for("complaints"))
