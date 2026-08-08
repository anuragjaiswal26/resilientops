# AWS's official Python SDK — lets Python talk to any AWS service
import boto3
# Simple HTTP client, used to call our app's /health endpoint
import requests
# Used to pace repeated checks
import time

# Create a CloudWatch client — this object knows how to send data TO CloudWatch's API
cloudwatch = boto3.client("cloudwatch", region_name="ap-southeast-2")

# The endpoint we're checking — via the port-forward tunnel
APP_URL = "http://localhost:8080/health"


def check_health():
    """Calls the app's /health endpoint and returns 1 (healthy) or 0 (unhealthy)."""
    try:
        # Call the endpoint, give up after 5 seconds if no reply
        response = requests.get(APP_URL, timeout=5)
        if response.status_code == 200:                     # HTTP 200 means "OK" — the standard success code
            # 1 = healthy, in a format CloudWatch metrics understand (numbers, not text)
            return 1
        # Any other status code counts as unhealthy
        return 0
    except requests.exceptions.RequestException:
        # If the request fails entirely (timeout, connection refused), treat as unhealthy
        return 0


def publish_metric(value):
    """Sends a single data point to CloudWatch under a custom metric name."""
    cloudwatch.put_metric_data(
        # A "folder" for our custom metrics — keeps them separate from AWS's own metrics
        Namespace="ResilientOps",
        MetricData=[
            {
                # The specific metric name — this is what we'll build an alarm on
                "MetricName": "AppHealthCheck",
                "Value": value,                                     # The actual number: 1 or 0
                # CloudWatch requires a unit; "None" is valid for a simple boolean-style metric
                "Unit": "None",
            }
        ],
    )


if __name__ == "__main__":
    print("Starting synthetic health check loop (Ctrl+C to stop)...")
    while True:                                              # Run forever until manually stopped
        # Check the app right now
        result = check_health()
        # Send that result to CloudWatch
        publish_metric(result)
        # Just for readable terminal output
        status_word = "HEALTHY" if result == 1 else "UNHEALTHY"
        print(f"Checked app: {status_word} — published metric value {result}")
        # Wait 30 seconds before checking again
        time.sleep(30)
