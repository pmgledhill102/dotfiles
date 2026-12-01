# Cloud Monitoring in a sandbox

Read this before wiring a Monitoring notification channel to anything that
needs a grant, above all a channel of type `pubsub`. The trap is not
sandbox-specific: any project that sends Monitoring alerts to Pub/Sub hits it.

## What differs here

A `pubsub` notification channel publishes as the Monitoring notification
service agent, `service-<number>@gcp-sa-monitoring-notification.iam.gserviceaccount.com`,
so the topic must grant that account `roles/pubsub.publisher`. **Google
creates the account lazily.** Neither enabling `monitoring.googleapis.com` nor
creating the channel is guaranteed to have created it by the time the grant
runs. Seen once: the channel existed 2 seconds before the grant, and the
account still did not. The grant then fails with:

```text
Error setting IAM policy for pubsub topic ".../topics/monitoring-alerts": googleapi: Error 400: Service account service-<number>@gcp-sa-monitoring-notification.iam.gserviceaccount.com does not exist.
```

`terraform plan` cannot see this coming, so it surfaces only at apply, and
leaves the apply half done: every resource but the grant.

The fix is to create the agent explicitly before any grant names it, and to
grant the member that creation returns. **Never build the email from the
project number by hand**: a hand-built email names an account that may not
exist yet, and nothing orders it after the creation.

The same is true of other Google service agents (`gcp-sa-*` accounts): many
are created lazily, the first time the service needs them. The service
identity call creates one on demand and returns it, so it is the reliable way
to get one before granting it anything.

## The script

```sh
gcp-sandbox monitoring
```

No arguments: Monitoring and Pub/Sub are not regional. Run it even if another
session may have: creating an identity that already exists returns the same
account, and the script prints the same summary either way.

## What it creates

| Resource | Name |
| --- | --- |
| APIs | Cloud Monitoring and Pub/Sub, enabled |
| Service agent | the Monitoring notification service agent, through `gcloud beta services identity create --service monitoring.googleapis.com` |

It creates no topic, channel or grant: those belong to the work, not to the
sandbox's setup.

## The flags to use afterwards

Copy the `member` from the script's summary, `serviceAccount:<agent email>`,
into the grant on your topic with `roles/pubsub.publisher`.

In Terraform, do what the script does in the same root, so a fresh project
applies cleanly on the first run:

```hcl
resource "google_project_service_identity" "monitoring" {
  provider = google-beta
  service  = "monitoring.googleapis.com"
}

resource "google_pubsub_topic_iam_member" "monitoring_publisher" {
  topic  = google_pubsub_topic.alerts.id
  role   = "roles/pubsub.publisher"
  member = google_project_service_identity.monitoring.member
}
```

Granting `.member` is what orders the grant after the creation. The resource
is only in `google-beta`, so the root needs that provider too. Pin it to the
same major version as `google`.

## Known traps

- **`Service account service-<number>@gcp-sa-monitoring-notification.iam.gserviceaccount.com does not exist`**
  on a topic grant: the agent was never created. Create it as above and grant
  its member. It is not propagation, and waiting does not fix it.
- **`gcloud beta`** is not in the image's SDK. In a cloud sandbox gcloud
  installs the component itself on first use, with prompts disabled, so the
  script's first run takes a few seconds longer.

## Cost

The service agent, a topic and a channel cost nothing while idle. Pub/Sub
bills for messages, and an alert policy that fires a few times a day costs
nothing against the monthly budget.
