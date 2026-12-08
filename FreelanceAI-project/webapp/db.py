import pyodbc
from config import CONN_STR

def get_conn():
    return pyodbc.connect(CONN_STR)

def _rows(cur):
    cols = [c[0] for c in cur.description]
    return [dict(zip(cols, row)) for row in cur.fetchall()]

def query(sql, params=()):
    conn = get_conn()
    try:
        cur = conn.cursor()
        cur.execute(sql, params)
        return _rows(cur) if cur.description else []
    finally:
        conn.close()

def query_one(sql, params=()):
    rows = query(sql, params)
    return rows[0] if rows else None

def query_sets(sql, params=()):
    conn = get_conn()
    try:
        cur = conn.cursor()
        cur.execute(sql, params)
        sets = []
        while True:
            if cur.description:
                sets.append(_rows(cur))
            if not cur.nextset():
                break
        return sets
    finally:
        conn.close()

def execute(sql, params=()):
    conn = get_conn()
    try:
        cur = conn.cursor()
        cur.execute(sql, params)
        conn.commit()
    finally:
        conn.close()

def execute_returning(sql, params=()):
    conn = get_conn()
    try:
        cur = conn.cursor()
        cur.execute(sql, params)
        while cur.description is None and cur.nextset():
            pass
        value = cur.fetchone()[0]
        conn.commit()
        return value
    finally:
        conn.close()

def clean_error(err):
    text = str(err)
    if "]" in text:
        text = text.split("]")[-1]
    text = text.split(" (")[0].strip(" '\")")
    if "duplicate key" in text.lower() or "unique" in text.lower():
        return "That record already exists (duplicate value)."
    if "conflicted with the FOREIGN KEY" in text or "REFERENCE constraint" in text:
        return "This record is used by other records, so it cannot be changed or deleted."
    if "CHECK constraint" in text:
        return "One of the values is not allowed (it breaks a rule of the database)."
    return text or "Database error"
