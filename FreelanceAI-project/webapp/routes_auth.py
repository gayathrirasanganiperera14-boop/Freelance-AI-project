import hashlib, hmac, secrets, string
from flask import render_template, request, redirect, url_for, flash, session
from db import query, query_one, execute
from helpers import HOME, safe, field

COUNTRIES = [
"Afghanistan","Albania","Algeria","Andorra","Angola","Antigua and Barbuda","Argentina","Armenia","Australia","Austria",
"Azerbaijan","Bahamas","Bahrain","Bangladesh","Barbados","Belarus","Belgium","Belize","Benin","Bhutan","Bolivia",
"Bosnia and Herzegovina","Botswana","Brazil","Brunei","Bulgaria","Burkina Faso","Burundi","Cambodia","Cameroon","Canada",
"Cape Verde","Central African Republic","Chad","Chile","China","Colombia","Comoros","Congo","Costa Rica","Croatia","Cuba",
"Cyprus","Czechia","Denmark","Djibouti","Dominica","Dominican Republic","Ecuador","Egypt","El Salvador","Estonia","Eswatini",
"Ethiopia","Fiji","Finland","France","Gabon","Gambia","Georgia","Germany","Ghana","Greece","Grenada","Guatemala","Guinea",
"Guyana","Haiti","Honduras","Hungary","Iceland","India","Indonesia","Iran","Iraq","Ireland","Israel","Italy","Jamaica",
"Japan","Jordan","Kazakhstan","Kenya","Kiribati","Kuwait","Kyrgyzstan","Laos","Latvia","Lebanon","Lesotho","Liberia",
"Libya","Liechtenstein","Lithuania","Luxembourg","Madagascar","Malawi","Malaysia","Maldives","Mali","Malta","Mauritania",
"Mauritius","Mexico","Micronesia","Moldova","Monaco","Mongolia","Montenegro","Morocco","Mozambique","Myanmar","Namibia",
"Nauru","Nepal","Netherlands","New Zealand","Nicaragua","Niger","Nigeria","North Korea","North Macedonia","Norway","Oman",
"Pakistan","Palau","Panama","Papua New Guinea","Paraguay","Peru","Philippines","Poland","Portugal","Qatar","Romania",
"Russia","Rwanda","Saint Kitts and Nevis","Saint Lucia","Saint Vincent and the Grenadines","Samoa","San Marino",
"Sao Tome and Principe","Saudi Arabia","Senegal","Serbia","Seychelles","Sierra Leone","Singapore","Slovakia","Slovenia",
"Solomon Islands","Somalia","South Africa","South Korea","South Sudan","Spain","Sri Lanka","Sudan","Suriname","Sweden",
"Switzerland","Syria","Taiwan","Tajikistan","Tanzania","Thailand","Timor-Leste","Togo","Tonga","Trinidad and Tobago",
"Tunisia","Turkey","Turkmenistan","Tuvalu","Uganda","Ukraine","United Arab Emirates","United Kingdom","United States",
"Uruguay","Uzbekistan","Vanuatu","Vatican City","Venezuela","Vietnam","Yemen","Zambia","Zimbabwe"]

ITERATIONS = 260000

def hash_password(password):
    salt = secrets.token_hex(16)
    digest = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), salt.encode("utf-8"), ITERATIONS).hex()
    return f"pbkdf2_sha256:{ITERATIONS}:{salt}:{digest}"

def verify_password(password, encoded):
    try:
        algorithm, rounds, salt, expected = encoded.split(":", 3)
        if algorithm != "pbkdf2_sha256":
            return False
        actual = hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), salt.encode("utf-8"), int(rounds)).hex()
        return hmac.compare_digest(actual, expected)
    except (ValueError, AttributeError):
        return False

def _password_ok(password):
    return len(password) >= 8 and any(c.isalpha() for c in password) and any(c.isdigit() for c in password)

def register(app):
    @app.route("/")
    def index():
        return redirect(url_for("public_home"))

    @app.route("/login", methods=["GET", "POST"])
    def login():
        if request.method == "POST":
            role = request.form.get("role", "")
            email = request.form.get("email", "").strip().lower()
            password = request.form.get("password", "")
            user = None
            if role == "Freelancer":
                user = query_one("SELECT FreelancerID AS UserID, FirstName+' '+LastName AS DisplayName, PasswordHash FROM Freelancer WHERE LOWER(Email)=? AND AccountStatus='Active'", (email,))
            elif role == "Client":
                user = query_one("SELECT ClientID AS UserID, ClientName AS DisplayName, PasswordHash FROM Client WHERE LOWER(Email)=? AND AccountStatus='Active'", (email,))
            elif role in ("Admin", "Manager"):
                user = query_one("SELECT StaffID AS UserID, FullName AS DisplayName, PasswordHash FROM Staff WHERE LOWER(Email)=? AND Role=? AND AccountStatus='Active'", (email, role))
            if not user or not user["PasswordHash"] or not verify_password(password, user["PasswordHash"]):
                flash("That email and password do not match. Please try again.", "error")
                return redirect(url_for("login"))
            session.clear()
            session.update(role=role, uid=int(user["UserID"]), uname=user["DisplayName"])
            return redirect(url_for("home"))
        return render_template("login.html", title="Log in")

    @app.route("/logout")
    def logout():
        session.clear()
        return redirect(url_for("public_home"))

    @app.route("/home")
    def home():
        role = session.get("role")
        return redirect(url_for(HOME.get(role, "public_home")))

    @app.route("/change-password", methods=["GET", "POST"])
    def change_password():
        if not session.get("role"):
            return redirect(url_for("login"))
        if request.method == "POST":
            current_pw = request.form.get("current_password", "")
            new_pw = request.form.get("new_password", "")
            confirm = request.form.get("confirm_password", "")
            role, uid = session["role"], session["uid"]
            if role == "Freelancer":
                row = query_one("SELECT PasswordHash FROM Freelancer WHERE FreelancerID=?", (uid,))
            elif role == "Client":
                row = query_one("SELECT PasswordHash FROM Client WHERE ClientID=?", (uid,))
            else:
                row = query_one("SELECT PasswordHash FROM Staff WHERE StaffID=?", (uid,))
            if not row or not verify_password(current_pw, row["PasswordHash"] or ""):
                flash("Current password is incorrect.", "error")
            elif not _password_ok(new_pw):
                flash("Use at least 8 characters, including a letter and a number.", "error")
            elif new_pw != confirm:
                flash("The new passwords do not match.", "error")
            else:
                execute("EXEC sp_SetPassword ?,?,?", (role, uid, hash_password(new_pw)))
                flash("Done! Your password has been changed.", "ok")
                return redirect(url_for("home"))
        return render_template("change_password.html", title="Change password")

    @app.route("/freelancers/new", methods=["GET", "POST"])
    def freelancer_new():
        countries = [(c,c) for c in COUNTRIES]
        fields = [field("first", "First name", required=True), field("last", "Last name", required=True),
                  field("email", "Email", "email", required=True), field("password", "Password", "password", required=True),
                  field("confirm", "Confirm password", "password", required=True), field("phone", "Phone"),
                  field("country", "Country", "select", options=countries, required=True),
                  field("rate", "Hourly rate (USD)", "number", step="0.01", min="0.01"),
                  field("bio", "Short bio", "textarea")]
        if request.method == "POST":
            f = request.form
            if not _password_ok(f.get("password","")) or f.get("password") != f.get("confirm"):
                flash("Passwords must match and contain at least 8 characters, a letter and a number.", "error")
            else:
                return safe(lambda: execute(
                    "INSERT INTO Freelancer (FirstName,LastName,Email,PasswordHash,Phone,Country,HourlyRate,Bio) VALUES (?,?,?,?,?,?,?,?)",
                    (f["first"], f["last"], f["email"].strip().lower(), hash_password(f["password"]), f["phone"] or None,
                     f["country"], f["rate"] or None, f["bio"] or None)),
                    "Freelancer account created. You can now log in.", url_for("login"))
        return render_template("form.html", title="Register as a freelancer", fields=fields, back=url_for("login"))

    @app.route("/clients/new", methods=["GET", "POST"])
    def client_new():
        fields = [field("name", "Client name", required=True),
                  field("org", "Organization (leave empty for individuals)"),
                  field("email", "Email", "email", required=True), field("password", "Password", "password", required=True),
                  field("confirm", "Confirm password", "password", required=True), field("phone", "Phone"),
                  field("country", "Country", "select", options=[(c,c) for c in COUNTRIES], required=True)]
        if request.method == "POST":
            f = request.form
            if not _password_ok(f.get("password","")) or f.get("password") != f.get("confirm"):
                flash("Passwords must match and contain at least 8 characters, a letter and a number.", "error")
            else:
                return safe(lambda: execute(
                    "INSERT INTO Client (ClientName,OrganizationName,Email,PasswordHash,Phone,Country) VALUES (?,?,?,?,?,?)",
                    (f["name"], f["org"] or None, f["email"].strip().lower(), hash_password(f["password"]),
                     f["phone"] or None, f["country"])),
                    "Client account created. You can now log in.", url_for("login"))
        return render_template("form.html", title="Register as a client", fields=fields, back=url_for("login"))

    @app.route("/public")
    def public_home():
        term = request.args.get("q", "").strip()
        if term:
            pattern = "%" + term + "%"
            services = query("SELECT TOP 6 ServiceID, ServiceName, Category, Description, BasePrice FROM AIService WHERE ServiceName LIKE ? OR Category LIKE ? ORDER BY ServiceName", (pattern, pattern))
            projects = query("SELECT TOP 6 ProjectID, Title, Budget, Deadline, ServiceName FROM vw_OpenProjects WHERE Title LIKE ? OR ServiceName LIKE ? ORDER BY ProjectID DESC", (pattern, pattern))
            freelancers = query("SELECT TOP 6 FreelancerID, FreelancerName, Country, AvgRating FROM vw_FreelancerProjectSummary WHERE FreelancerName LIKE ? OR Country LIKE ? ORDER BY AvgRating DESC", (pattern, pattern))
        else:
            services = query("SELECT TOP 6 ServiceID, ServiceName, Category, Description, BasePrice FROM AIService ORDER BY ServiceName")
            projects = query("SELECT TOP 6 ProjectID, Title, Budget, Deadline, ServiceName FROM vw_OpenProjects ORDER BY ProjectID DESC")
            freelancers = query("SELECT TOP 6 FreelancerID, FreelancerName, Country, AvgRating FROM vw_FreelancerProjectSummary ORDER BY AvgRating DESC")
        return render_template("public_home.html", title="NeuralGig | AI freelance marketplace",
                               services=services, projects=projects, freelancers=freelancers, search_term=term)

    @app.route("/my-dashboard")
    def personal_dashboard():
        if not session.get("role"):
            return redirect(url_for("login"))
        role, uid = session["role"], session["uid"]
        if role == "Freelancer":
            stats = query_one("""SELECT
                (SELECT COUNT(*) FROM Assignment a JOIN Proposal p ON p.ProposalID=a.ProposalID WHERE p.FreelancerID=? AND a.Status='In Progress') AS ActiveJobs,
                (SELECT COUNT(*) FROM Assignment a JOIN Proposal p ON p.ProposalID=a.ProposalID WHERE p.FreelancerID=? AND a.Status='Delivered') AS AwaitingApproval,
                (SELECT COUNT(*) FROM Proposal WHERE FreelancerID=? AND Status='Pending') AS PendingProposals,
                (SELECT COUNT(*) FROM Assignment a JOIN Proposal p ON p.ProposalID=a.ProposalID WHERE p.FreelancerID=? AND a.Status='Completed' AND NOT EXISTS (SELECT 1 FROM Review r WHERE r.AssignmentID=a.AssignmentID AND r.ReviewerType='Freelancer')) AS ReviewsToWrite,
                (SELECT ISNULL(SUM(pay.Amount-dbo.fn_PlatformFee(pay.Amount)),0) FROM Payment pay JOIN Assignment a ON a.AssignmentID=pay.AssignmentID JOIN Proposal p ON p.ProposalID=a.ProposalID WHERE p.FreelancerID=? AND pay.PaymentStatus='Completed') AS PaymentsReceived""", (uid,uid,uid,uid,uid))
            recommended = query("""SELECT DISTINCT pr.ProjectID, pr.Title, pr.Budget, s.ServiceName FROM Project pr
                JOIN AIService s ON s.ServiceID=pr.ServiceID JOIN ProjectSkill ps ON ps.ProjectID=pr.ProjectID
                JOIN FreelancerSkill fs ON fs.SkillID=ps.SkillID AND fs.FreelancerID=?
                WHERE pr.Status='Open' AND CASE fs.ProficiencyLevel WHEN 'Expert' THEN 3 WHEN 'Intermediate' THEN 2 ELSE 1 END >=
                CASE ps.RequiredLevel WHEN 'Expert' THEN 3 WHEN 'Intermediate' THEN 2 ELSE 1 END
                ORDER BY pr.ProjectID DESC""", (uid,))
        elif role == "Client":
            stats = query_one("""SELECT
                (SELECT COUNT(*) FROM Project WHERE ClientID=? AND Status='Open') AS OpenProjects,
                (SELECT COUNT(*) FROM Proposal p JOIN Project pr ON pr.ProjectID=p.ProjectID WHERE pr.ClientID=? AND p.Status='Pending') AS ProposalsToReview,
                (SELECT COUNT(*) FROM Assignment a JOIN Proposal p ON p.ProposalID=a.ProposalID JOIN Project pr ON pr.ProjectID=p.ProjectID WHERE pr.ClientID=? AND a.Status='Delivered') AS DeliveriesToApprove,
                (SELECT ISNULL(SUM(dbo.fn_OutstandingAmount(a.AssignmentID)),0) FROM Assignment a JOIN Proposal p ON p.ProposalID=a.ProposalID JOIN Project pr ON pr.ProjectID=p.ProjectID WHERE pr.ClientID=? AND a.Status='Completed') AS PaymentsDue,
                (SELECT COUNT(*) FROM Assignment a JOIN Proposal p ON p.ProposalID=a.ProposalID JOIN Project pr ON pr.ProjectID=p.ProjectID WHERE pr.ClientID=? AND a.Status='Completed' AND NOT EXISTS (SELECT 1 FROM Review r WHERE r.AssignmentID=a.AssignmentID AND r.ReviewerType='Client')) AS ReviewsToWrite""", (uid,uid,uid,uid,uid))
            recommended = []
        else:
            return redirect(url_for("dashboard"))
        return render_template("personal_dashboard.html", title="My dashboard", role=role, stats=stats, recommended=recommended)

    @app.route("/admin/reset-password/<role>/<int:user_id>", methods=["POST"])
    def admin_reset_password(role, user_id):
        if session.get("role") != "Admin":
            flash("Administrator access is required.", "error")
            return redirect(url_for("login"))
        if role not in ("Freelancer", "Client", "Admin", "Manager"):
            flash("Invalid account role.", "error")
            return redirect(url_for("accounts"))
        temporary = "Temp-" + secrets.token_urlsafe(9) + "9"
        execute("EXEC sp_SetPassword ?,?,?", (role, user_id, hash_password(temporary)))
        return render_template("temporary_password.html", title="Temporary password", temporary=temporary)
