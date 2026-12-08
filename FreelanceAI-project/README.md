# NeuralGig

NeuralGig is a freelancing platform for AI projects and services. Clients post AI projects, freelancers send proposals, and the platform tracks the work, the payments and the reviews. It was built for the PUSL2019 Information Management & Retrieval coursework.

The website is written in Python with Flask. The data lives in a Microsoft SQL Server database called FreelanceAI.

## What you need

- Python 3.10 or newer
- SQL Server (Express is fine) and SQL Server Management Studio
- Microsoft ODBC Driver 17 or 18 for SQL Server

## How to run it

1. Open `freelance_platform.sql` in SSMS and press F5. This creates the FreelanceAI database with all tables, sample data, triggers, functions, views and stored procedures. It deletes and rebuilds FreelanceAI each time, so do not run it on a database you want to keep.
2. Open `webapp/config.py` and set `SERVER` to your SQL Server name. If you have ODBC Driver 18, change `DRIVER` too. You can also set these with the environment variables `DB_SERVER` and `DB_DRIVER`.
3. In a terminal inside the `webapp` folder run:

```
python -m venv venv
venv\Scripts\activate
pip install -r requirements.txt
python app.py
```

4. Open http://127.0.0.1:5000 in your browser.

The app uses Windows authentication by default. To use a SQL login instead, set `DB_USER` and `DB_PASSWORD`. Set `DEMO_MODE=0` to hide the demo logins from the login page, and set your own `SECRET_KEY` if you ever deploy it.

## Demo accounts

All demo accounts use the password `Demo@1234`.

| Role | Email |
|---|---|
| Administrator | admin@neuralgig.com |
| Manager | manager@neuralgig.com |
| Freelancer | nimal.perera@mail.com |
| Client | amal@brighttech.com |

## What it does

- Freelancers keep a profile with skills and services, browse open projects, send or withdraw proposals, post progress updates and deliver work.
- Clients post projects with requirements and skills, compare proposals, pick a freelancer, approve or return delivered work, pay and leave reviews.
- Administrators manage accounts, the skill and service lists, payments and complaints.
- Managers see a dashboard and reports on revenue, services, projects, freelancers and clients.
- Passwords are stored as salted PBKDF2-SHA256 hashes. Payments are simulated and no card details are saved.

## Database

There are 15 tables: Freelancer, Client, Staff, AISkill, AIService, FreelancerSkill, FreelancerService, Project, ProjectSkill, Proposal, Assignment, ProjectUpdate, Payment, Review and Complaint. The script also creates 5 triggers, 5 functions, 10 views and 20 stored procedures.

`demo_tests.sql` holds statements that change data, such as assigning a freelancer or cancelling a project, and two that are supposed to fail (an overpayment and a review on unfinished work). Run them one at a time after the main script, and run the main script again when you want the original data back.

## Folders

```
freelance_platform.sql   database script
demo_tests.sql           statements for trying the triggers and procedures
webapp/
  app.py                 starts the Flask app
  config.py              database connection settings
  db.py                  small helpers for running queries
  helpers.py             role checks and shared form helpers
  routes_auth.py         login, registration and password pages
  routes_people.py       freelancer and client profiles, skills, services
  routes_projects.py     projects, requirements and proposals
  routes_work.py         assignments, delivery, payments, reviews, complaints
  routes_admin.py        administrator pages
  routes_manager.py      dashboard and reports
  templates/             HTML pages
  static/                stylesheet and the Chart.js library
```

Chart.js is included under its own MIT licence.

## Team
- [@gayathrirasanganiperera14-boop](https://github.com/gayathrirasanganiperera14-boop)
- [@dew454](https://github.com/dew454)
- [@gbhbkarunarathne](https://github.com/gbhbkarunarathne)
- [@laksara2003](https://github.com/laksara2003)
- [@Sasanga13](https://github.com/Sasanga13)
- [@vidu2004sath](https://github.com/vidu2004sath)
