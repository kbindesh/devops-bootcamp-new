import os
import psycopg2
from flask import Flask, jsonify

app = Flask(__name__)

DB_HOST = os.getenv("DB_HOST", "postgres-db")
DB_NAME = os.getenv("DB_NAME", "bootcamp")
DB_USER = os.getenv("DB_USER", "admin")
DB_PASS = os.getenv("DB_PASS", "secretpass")

@app.route("/")
def index():
    return jsonify({
        "service": "networking-api",
        "configured_db_host": DB_HOST
    })

@app.route("/db-check")
def db_check():
    try:
        conn = psycopg2.connect(
            host=DB_HOST,
            dbname=DB_NAME,
            user=DB_USER,
            password=DB_PASS,
            connect_timeout=3
        )
        cur = conn.cursor()
        cur.execute("SELECT version();")
        db_version = cur.fetchone()[0]
        cur.close()
        conn.close()
        return jsonify({
            "status": "connected",
            "resolved_host": DB_HOST,
            "postgres_version": db_version
        }), 200
    except Exception as e:
        return jsonify({
            "status": "error",
            "resolved_host": DB_HOST,
            "details": str(e)
        }), 500

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
