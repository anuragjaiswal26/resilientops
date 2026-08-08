from fastapi import FastAPI                        # FastAPI: the web framework that handles HTTP requests
import time                                          # Used to simulate slow responses if needed later

app = FastAPI()                                      # Create the actual web application object

# A simple in-memory flag — when True, /health starts reporting unhealthy.
# This is our "break the app on purpose" switch for later incident simulation.
unhealthy = False

@app.get("/")                                        # Root endpoint — just so hitting the base URL doesn't 404
def root():
    return {"message": "ResilientOps app is running"}   # Basic confirmation the app is alive

@app.get("/health")                                  # Kubernetes and our monitoring script will call this repeatedly
def health():
    if unhealthy:                                      # If someone flipped the switch via /fail...
        return {"status": "unhealthy"}, 500              # ...report failure with an HTTP 500 error code
    return {"status": "healthy"}                         # Otherwise, everything's fine

@app.get("/metrics")                                  # A placeholder endpoint for basic app metrics
def metrics():
    return {"uptime_check": "ok", "unhealthy_flag": unhealthy}  # Reports current state, useful for debugging

@app.post("/fail")                                    # Deliberately trigger a failure state (for testing/demos)
def trigger_fail():
    global unhealthy
    unhealthy = True                                    # Flip the switch — /health will now report unhealthy
    return {"message": "App is now reporting unhealthy"}

@app.post("/recover")                                 # Deliberately clear the failure state
def recover():
    global unhealthy
    unhealthy = False                                   # Flip the switch back — /health reports healthy again
    return {"message": "App has recovered"}