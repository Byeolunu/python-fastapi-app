
FROM python:3.13-slim

# Prevent Python from creating .pyc files and display logs immediately
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /code

# Install dependencies first to optimize Docker cache
COPY requirements.txt .
RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir -r requirements.txt

# Copy application code
COPY ./app /code/app

# Create a non-privileged user
RUN adduser --disabled-password --gecos "" appuser && chown -R appuser /code
USER appuser

EXPOSE 8000

CMD ["uvicorn", "app.mainn:app", "--host", "0.0.0.0", "--port", "8000"]
