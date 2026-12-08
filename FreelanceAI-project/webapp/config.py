import os

SERVER = os.environ.get("DB_SERVER", r"localhost\SQLEXPRESS")
DATABASE = os.environ.get("DB_NAME", "FreelanceAI")

DRIVER = os.environ.get("DB_DRIVER", "ODBC Driver 17 for SQL Server")

if os.environ.get("DB_USER"):
    CONN_STR = (
        f"DRIVER={{{DRIVER}}};SERVER={SERVER};DATABASE={DATABASE};"
        f"UID={os.environ['DB_USER']};PWD={os.environ.get('DB_PASSWORD', '')};"
        "TrustServerCertificate=yes;"
    )
else:
    CONN_STR = (
        f"DRIVER={{{DRIVER}}};SERVER={SERVER};DATABASE={DATABASE};"
        "Trusted_Connection=yes;TrustServerCertificate=yes;"
    )

SECRET_KEY = os.environ.get("SECRET_KEY", "change-this-for-flash-messages")

DEMO_MODE = os.environ.get("DEMO_MODE", "1").lower() in ("1", "true", "yes", "on")
