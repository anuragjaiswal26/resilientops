# ---------- SNS topic: the "broadcast list" that alarms publish to ----------
resource "aws_sns_topic" "alerts" {
  name = "resilientops-alerts" # Name of this notification topic

  tags = {
    Project = "resilientops"
  }
}

# ---------- Email subscription: YOU, subscribing to that broadcast list ----------
resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn # Subscribe to the topic above
  protocol  = "email"                  # Deliver via email (SMS, Lambda, etc. are other valid options)
  endpoint  = "iwork.anurag@gmail.com" # Replace with your real email address
}

# ---------- CloudWatch Alarm: watches our custom metric, fires if it looks unhealthy ----------
resource "aws_cloudwatch_metric_alarm" "app_unhealthy" {
  alarm_name          = "resilientops-app-unhealthy" # Name shown in the CloudWatch console
  comparison_operator = "LessThanThreshold"          # Fire when the metric value is LESS than the threshold below
  evaluation_periods  = 2                            # Must breach the threshold for 2 consecutive periods before firing — avoids false alarms from a single blip
  metric_name         = "AppHealthCheck"             # Matches the MetricName our Python script publishes
  namespace           = "ResilientOps"               # Matches the Namespace our Python script publishes under
  period              = 30                           # Each "period" is 30 seconds, matching our script's check interval
  statistic           = "Average"                    # Average the metric's value within each period
  threshold           = 1                            # Compare against the value 1
  alarm_description   = "Fires when the app's synthetic health check reports unhealthy (metric value below 1) for 2 consecutive checks"
  alarm_actions       = [aws_sns_topic.alerts.arn] # WHAT TO DO when the alarm fires: publish to our SNS topic
  ok_actions          = [aws_sns_topic.alerts.arn] # ALSO notify when it recovers back to healthy — good practice, so you know when an incident ends
  treat_missing_data  = "breaching"                # If no data arrives at all (e.g. script stopped), TREAT THAT AS UNHEALTHY too — silence is itself a bad sign

  tags = {
    Project = "resilientops"
  }
}

# ---------- Dashboard: a visual view of the metric, for humans ----------
resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "resilientops-dashboard" # Name shown in the CloudWatch console

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric" # This widget shows a metric graph
        x      = 0        # Horizontal position on the dashboard grid
        y      = 0        # Vertical position
        width  = 12       # Width in grid units
        height = 6        # Height in grid units
        properties = {
          metrics = [
            ["ResilientOps", "AppHealthCheck"] # Which metric to plot: our custom synthetic check
          ]
          period = 30 # Match the check interval
          stat   = "Average"
          region = "ap-southeast-2"
          title  = "App Health (1 = healthy, 0 = unhealthy)"
        }
      }
    ]
  })
}

output "dashboard_url" {
  value = "https://ap-southeast-2.console.aws.amazon.com/cloudwatch/home?region=ap-southeast-2#dashboards:name=resilientops-dashboard" # Direct link to view it
}
