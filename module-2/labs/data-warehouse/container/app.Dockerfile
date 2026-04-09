FROM python:3.11-slim

WORKDIR /app

COPY app/ .

# Install Python dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Create directories for data and results
RUN mkdir -p /data /results

CMD ["python", "app/seed.py"]