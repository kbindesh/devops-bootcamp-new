FROM python:3.12-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY app.py .

# BUG 4: Container runs as root (UID 0)! Add a non-root user and switch to it with USER.

EXPOSE 5000
CMD ["python", "app.py"]
