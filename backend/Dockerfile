FROM python:3.10-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .

CMD ["sh", "-c", "python run_migrations.py && uvicorn main:app --host 0.0.0.0 --port 7860 --workers 3 --loop uvloop --http httptools"]
