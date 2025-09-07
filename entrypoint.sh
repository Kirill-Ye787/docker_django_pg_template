#!/usr/bin/env bash
set -e

echo "Waiting for Postgres at $DB_HOST:$DB_PORT ..."
python - <<'PYCODE'
import os, time, sys
import psycopg
host = os.getenv("DB_HOST","db")
port = int(os.getenv("DB_PORT","5432"))
user = os.getenv("POSTGRES_USER","app_user")
pwd  = os.getenv("POSTGRES_PASSWORD","app_password")
db   = os.getenv("POSTGRES_DB","app_db")
for i in range(30):
    try:
        with psycopg.connect(host=host, port=port, user=user, password=pwd, dbname=db, connect_timeout=3):
            print("Postgres is ready.")
            break
    except Exception as e:
        print(f"Postgres not ready yet ({i+1}/30):", e)
        time.sleep(2)
else:
    print("Could not connect to Postgres. Exiting.")
    sys.exit(1)
PYCODE

echo "Apply migrations..."
python manage.py migrate --noinput

if [ "${DJANGO_SUPERUSER_NAME-}" != "" ]; then
  echo "Create superuser if not exists..."
  python manage.py shell <<'PYCODE'
import os
from django.contrib.auth import get_user_model
User = get_user_model()
username = os.getenv("DJANGO_SUPERUSER_NAME")
email = os.getenv("DJANGO_SUPERUSER_EMAIL")
password = os.getenv("DJANGO_SUPERUSER_PASSWORD")
if username and password and not User.objects.filter(username=username).exists():
    User.objects.create_superuser(username=username, email=email, password=password)
    print("Superuser created.")
else:
    print("Superuser already exists or env not set.")
PYCODE
fi

echo "Collect static..."
python manage.py collectstatic --noinput

echo "Starting server..."
exec "$@"
