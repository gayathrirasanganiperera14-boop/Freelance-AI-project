import pyodbc
from flask import render_template, request, flash
from db import query, query_one, query_sets, clean_error
from helpers import role_required, num

def register(app):

    @app.route("/dashboard")
    @role_required("Admin", "Manager")
    def dashboard():
        stats = query_one("""
            SELECT (SELECT COUNT(*) FROM Freelancer) AS Freelancers,
                   (SELECT COUNT(*) FROM Client) AS Clients,
                   (SELECT COUNT(*) FROM Project WHERE Status='Open') AS OpenProjects,
                   (SELECT COUNT(*) FROM Assignment WHERE Status='In Progress') AS ActiveJobs,
                   (SELECT COUNT(*) FROM Complaint WHERE Status <> 'Resolved') AS OpenComplaints,
                   (SELECT ISNULL(SUM(Amount),0) FROM Payment WHERE PaymentStatus='Completed') AS TotalPaid,
                   (SELECT ISNULL(SUM(dbo.fn_PlatformFee(Amount)),0) FROM Payment WHERE PaymentStatus='Completed') AS Revenue""")
        open_projects = query("SELECT TOP 6 * FROM vw_OpenProjects ORDER BY Deadline")
        revenue = query("EXEC sp_PaymentRevenueReport ?,?", ("2000-01-01", "2100-12-31"))
        status = query("SELECT Status, TotalProjects FROM vw_ProjectStatusSummary")
        charts = dict(
            revenue_labels=[f"{r['PayYear']}-{r['PayMonth']:02d}" for r in revenue],
            revenue_values=[num(r["TotalPaid"]) for r in revenue],
            status_labels=[s["Status"] for s in status],
            status_values=[s["TotalProjects"] for s in status])
        return render_template("dashboard.html", title="Platform overview", s=stats,
                               open_projects=open_projects, charts=charts)

    @app.route("/reports")
    @role_required("Admin", "Manager")
    def reports():
        start = request.args.get("from", "2026-01-01")
        end = request.args.get("to", "2026-12-31")
        revenue = []
        try:
            revenue = query("EXEC sp_PaymentRevenueReport ?,?", (start, end))
        except pyodbc.Error as e:
            flash(clean_error(e), "error")
        services = query("SELECT * FROM vw_ServiceReport ORDER BY TotalBudget DESC")
        status = query("SELECT Status, TotalProjects, TotalBudget FROM vw_ProjectStatusSummary")
        top_freelancers = query("""SELECT TOP 5 FreelancerID, FreelancerName, Country, ProjectsCompleted, TotalEarned, AvgRating
                                   FROM vw_FreelancerProjectSummary ORDER BY TotalEarned DESC""")
        top_clients = query("""SELECT TOP 5 ClientID, ClientName, Organization, ProjectsPosted, TotalBudget
                               FROM vw_ClientProjectSummary ORDER BY TotalBudget DESC""")

        fid, cid = request.args.get("freelancer"), request.args.get("client")
        freelancer_report = query_sets("EXEC sp_FreelancerReport ?", (fid,)) if fid and fid.isdigit() else None
        client_report = query_sets("EXEC sp_ClientReport ?", (cid,)) if cid and cid.isdigit() else None

        charts = dict(
            revenue_labels=[f"{r['PayYear']}-{r['PayMonth']:02d}" for r in revenue],
            revenue_values=[num(r["TotalPaid"]) for r in revenue],
            fee_values=[num(r["PlatformRevenue"]) for r in revenue],
            status_labels=[s["Status"] for s in status],
            status_values=[s["TotalProjects"] for s in status],
            service_labels=[s["ServiceName"] for s in services],
            service_values=[num(s["TotalBudget"]) for s in services])
        return render_template(
            "reports.html", title="Reports", start=start, end=end, revenue=revenue, services=services,
            status=status, top_freelancers=top_freelancers, top_clients=top_clients, charts=charts,
            freelancer_report=freelancer_report, client_report=client_report, fid=fid, cid=cid,
            all_freelancers=query("SELECT FreelancerID, FirstName+' '+LastName AS Name FROM Freelancer ORDER BY FirstName"),
            all_clients=query("SELECT ClientID, ClientName FROM Client ORDER BY ClientName"))
