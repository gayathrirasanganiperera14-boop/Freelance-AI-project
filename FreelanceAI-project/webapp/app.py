import re
from flask import Flask, render_template, session
from config import SECRET_KEY, DEMO_MODE
from db import query_one
import routes_auth, routes_people, routes_projects, routes_work, routes_admin, routes_manager

app = Flask(__name__)
app.secret_key = SECRET_KEY

@app.context_processor
def inject_user():
    role, uid = session.get("role"), session.get("uid")
    review_badge = 0
    if role in ("Freelancer", "Client") and uid:
        try:
            if role == "Freelancer":
                row = query_one("""SELECT COUNT(*) AS N FROM Assignment a JOIN Proposal p ON p.ProposalID=a.ProposalID
                    WHERE p.FreelancerID=? AND a.Status='Completed' AND NOT EXISTS
                    (SELECT 1 FROM Review r WHERE r.AssignmentID=a.AssignmentID AND r.ReviewerType='Freelancer')""", (uid,))
            else:
                row = query_one("""SELECT COUNT(*) AS N FROM Assignment a JOIN Proposal p ON p.ProposalID=a.ProposalID
                    JOIN Project pr ON pr.ProjectID=p.ProjectID WHERE pr.ClientID=? AND a.Status='Completed' AND NOT EXISTS
                    (SELECT 1 FROM Review r WHERE r.AssignmentID=a.AssignmentID AND r.ReviewerType='Client')""", (uid,))
            review_badge = row["N"] if row else 0
        except Exception:
            review_badge = 0
    return dict(role=role, uid=uid, uname=session.get("uname"), config_demo=DEMO_MODE, review_badge=review_badge)

@app.template_filter("label")
def label(text):
    return re.sub(r"(?<=[a-z])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])", " ", str(text))

@app.errorhandler(404)
def not_found(e):
    return render_template("error.html", code=404, message="We could not find that page. The link may be old or mistyped."), 404

@app.errorhandler(400)
def bad_request(e):
    return render_template("error.html", code=400, message="Some details are missing from the form. Please go back and fill everything in."), 400

@app.errorhandler(500)
def server_error(e):
    return render_template("error.html", code=500,
                           message="Something went wrong on our side. Check that SQL Server is running and that config.py has the right server name."), 500

for module in (routes_auth, routes_people, routes_projects, routes_work, routes_admin, routes_manager):
    module.register(app)

if __name__ == "__main__":
    app.run(debug=True)
