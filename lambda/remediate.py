# Used to parse/build JSON for the Lambda's return value
import json
# Used to decode the cluster's certificate data
import base64
# Creates a temporary file to hold the cluster certificate
import tempfile
# Used for cooldown timestamps
import time
# The Kubernetes Python client library
from kubernetes import client
# Used to generate an EKS auth token WITHOUT the aws CLI binary
from botocore.signers import RequestSigner
# AWS SDK — used to fetch cluster connection details and talk to DynamoDB
import boto3

# Which cluster to connect to
CLUSTER_NAME = "resilientops-cluster"
# Which region it's in
REGION = "ap-southeast-2"
# Which Kubernetes namespace our app lives in
NAMESPACE = "default"
# Label selector used to find OUR app's pods specifically
APP_LABEL = "app=resilientops-app"
# Don't remediate again within 3 minutes of the last action
COOLDOWN_SECONDS = 180
# The cooldown-tracking table
DYNAMODB_TABLE = "resilientops-remediation-cooldown"


def get_cluster_info():
    """Fetches the cluster's connection details fresh, every time this runs."""
    eks = boto3.client(
        "eks", region_name=REGION)                    # Create an EKS API client
    # Ask AWS for this cluster's details
    cluster = eks.describe_cluster(name=CLUSTER_NAME)["cluster"]
    # Return just what we need: API address + cert
    return cluster["endpoint"], cluster["certificateAuthority"]["data"]


def build_kube_client():
    """Configures the Kubernetes client to talk to our EKS cluster, using THIS Lambda's own IAM identity."""
    endpoint, ca_data = get_cluster_info(
    )                             # Get fresh connection info

    # Kubernetes client expects a file path, not raw text
    ca_file = tempfile.NamedTemporaryFile(delete=False)
    # Decode from base64
    ca_file.write(base64.b64decode(ca_data))
    ca_file.close()

    # Generate an EKS auth token using botocore directly — no 'aws' CLI binary needed, works inside Lambda
    session = boto3.session.Session()
    client_ = session.client("sts", region_name=REGION)
    service_id = client_.meta.service_model.service_id
    signer = RequestSigner(
        service_id,
        REGION,
        "sts",
        "v4",
        session.get_credentials(),
        session.events,
    )
    params = {
        "method": "GET",
        "url": f"https://sts.{REGION}.amazonaws.com/?Action=GetCallerIdentity&Version=2011-06-15",
        "body": {},
        # Tells STS which cluster this token is for
        "headers": {"x-k8s-aws-id": CLUSTER_NAME},
        "context": {},
    }
    signed_url = signer.generate_presigned_url(
        params, region_name=REGION, expires_in=60, operation_name=""
    )
    token_data = "k8s-aws-v1." + base64.urlsafe_b64encode(
        signed_url.encode("utf-8")
        # EKS expects this exact "k8s-aws-v1." prefixed, base64 format
    ).decode("utf-8").rstrip("=")

    # Build a Kubernetes client configuration object
    configuration = client.Configuration()
    # Point it at our cluster's API address
    configuration.host = endpoint
    # Trust our cluster's certificate
    configuration.ssl_ca_cert = ca_file.name
    # Authenticate using the IAM-derived token
    configuration.api_key = {"authorization": f"Bearer {token_data}"}
    # Return a ready-to-use API client
    return client.ApiClient(configuration)


def in_cooldown():
    """Checks whether remediation ran too recently. Returns True if we should SKIP remediation."""
    dynamodb = boto3.client("dynamodb", region_name=REGION)
    try:
        response = dynamodb.get_item(
            TableName=DYNAMODB_TABLE,
            # We only ever use one fixed key — this table holds just one row
            Key={"lock_id": {"S": "remediation-lock"}}
        )
        if "Item" not in response:
            # No record of ever running before — safe to proceed
            return False
        last_run = float(response["Item"]["last_run_timestamp"]["N"])
        elapsed = time.time() - last_run
        # True if not enough time has passed yet
        return elapsed < COOLDOWN_SECONDS
    except Exception as e:
        # If DynamoDB itself has an issue, don't let that block real remediation
        print(f"Cooldown check failed, proceeding cautiously: {e}")
        return False


def record_remediation():
    """Records the current time as the last remediation timestamp."""
    dynamodb = boto3.client("dynamodb", region_name=REGION)
    dynamodb.put_item(
        TableName=DYNAMODB_TABLE,
        Item={
            "lock_id": {"S": "remediation-lock"},
            "last_run_timestamp": {"N": str(time.time())}
        }
    )


def lambda_handler(event, context):
    """This is the entry point AWS calls when the Lambda is triggered."""
    print("Remediation Lambda triggered by alarm")                        # Shows up in CloudWatch Logs — useful for debugging later

    # Check FIRST, before doing anything else
    if in_cooldown():
        print(
            "Still within cooldown period since last remediation — skipping to avoid a loop")
        return {
            "statusCode": 200,
            "body": json.dumps({"message": "Skipped — cooldown active"})
        }

    # Set up our connection to the cluster
    api_client = build_kube_client()
    # The specific Kubernetes API group for Pods
    v1 = client.CoreV1Api(api_client)

    # Find pods matching our app's label
    pods = v1.list_namespaced_pod(
        namespace=NAMESPACE, label_selector=APP_LABEL)
    deleted = []

    # Loop through any matching pods (normally just 1, for us)
    for pod in pods.items:
        print(f"Deleting unhealthy pod: {pod.metadata.name}")
        # Delete it — Kubernetes will auto-recreate it via the Deployment
        v1.delete_namespaced_pod(name=pod.metadata.name, namespace=NAMESPACE)
        deleted.append(pod.metadata.name)

    if deleted:
        # Remember that we just acted, so we don't loop
        record_remediation()

    return {
        "statusCode": 200,
        "body": json.dumps({"message": "Remediation complete", "deleted_pods": deleted})
    }
