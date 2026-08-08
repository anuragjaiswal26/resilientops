# Start from a small, official Python 3.12 base image (not the full-fat version — smaller = faster to pull/deploy)
FROM python:3.12-slim

# All following commands run inside /app inside the container
WORKDIR /app

# Copy just the dependency list first (not the whole app yet)
COPY requirements.txt .

# Install dependencies — done BEFORE copying app code, so Docker can cache this step
# and skip it on future rebuilds if requirements haven't changed
RUN pip install --no-cache-dir -r requirements.txt

# Now copy the actual application code in
COPY main.py .

# Documents that this container listens on port 8000 (informational only — doesn't actually open the port)
EXPOSE 8000

# The command that runs when the container starts.
# "0.0.0.0" means "listen on all network interfaces" — required so traffic
# from OUTSIDE the container (like Kubernetes health checks) can reach it
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]