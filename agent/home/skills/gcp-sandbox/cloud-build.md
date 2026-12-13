# Cloud Build in a sandbox

Read this before the first `gcloud builds submit` in a session, and before
anything that builds through Cloud Build for you, such as a Cloud Run deploy.

## What differs here

A bare `gcloud builds submit` fails twice in a sandbox, each time in a way
that reads like a permission bug:

1. **The default staging bucket is in the US multi-region**, which the
   location policy refuses: `HTTPError 412: 'us' violates constraint
   'constraints/gcp.resourceLocations'`.
2. **Builds run as the Compute default service account, which holds no
   roles** here. With a staging bucket in an allowed region, the next failure
   is `<number>-compute@developer.gserviceaccount.com does not have
   storage.objects.get access`.

The fix is a dedicated build service account, a staging bucket in an allowed
region, and a build that says where its logs go, because a build run as its
own service account has no default logs bucket. The script sets all of it up.

## The script

```sh
gcp-sandbox cloud-build <region>
```

Pick the region the rest of the work uses, from the allowed list the
[entry skill](SKILL.md#what-differs-here) says how to read. The script reads
the same policy and refuses a region it does not allow before creating
anything. Run it even if another session may have, or is running it now: it
creates only what is missing, reads a resource a sibling created mid-run as
`exists`, and prints the same summary either way.

## What it creates

Fixed names, so every session on the sandbox shares them:

| Resource | Name |
| --- | --- |
| APIs | Cloud Build, Artifact Registry and IAM, enabled |
| Service account | `cloud-build@<project>.iam.gserviceaccount.com` |
| Staging bucket | `gs://<project>-cloudbuild-<region>`, uniform access |
| Docker repository | `containers`, in `<region>` |
| Roles for the account | Storage Object Viewer on the bucket, Artifact Registry Writer on the repository, Logs Writer on the project |
| Build config | `cloudbuild-docker.yaml`, a local file under the user cache directory |

The build config is what a `--tag` build would have done, written out: docker
with BuildKit, the image pushed by `images:`, and `logging: CLOUD_LOGGING_ONLY`.
It takes the image name as the `_IMAGE` substitution.

## The flags to use afterwards

Copy them from the script's summary, which has the names filled in. Its shape:

- `--region <region>`
- `--service-account projects/<project>/serviceAccounts/<account email>`, the
  full resource form
- `--gcs-source-staging-dir gs://<bucket>/source`
- `--config <the build config it wrote>` and
  `--substitutions _IMAGE=<region>-docker.pkg.dev/<project>/containers/<name>`

With a `cloudbuild.yaml` of your own, keep the first three and set
`options: { logging: CLOUD_LOGGING_ONLY }` in it. Push to the `containers`
repository; the account can write nowhere else.

## Known traps

- **`gcr.io/cloud-builders/docker` uses the legacy builder by default**, which
  cannot parse `FROM --platform=$BUILDPLATFORM`. In a config of your own, set
  `env: ['DOCKER_BUILDKIT=1']` on the docker step. The script's config does.
- **Many concurrent `gcloud builds submit` calls hit 429 on `builds.get`.**
  Each one polls its own build, and when the quota trips gcloud reports a
  build that is still running as failed. To run several, submit each with
  `--async`, then poll them together with
  `gcloud builds list --region <region> --ongoing`.
- **The first submit after a fresh setup can fail with `PERMISSION_DENIED:
  Caller does not have required permission to use project`**, naming
  `roles/serviceusage.serviceUsageConsumer`. That is the Cloud Build API the
  script just enabled still propagating, not a missing role: it cleared about
  90 seconds after the API was first enabled. Reads on the API succeed during
  that window; only creating a build is refused. When the script enables the
  API itself, it submits one source-less probe build and waits, for up to
  three minutes, until that is accepted. If you still see the error, retry;
  do not grant the role.
- **A build that runs as the Compute default account** (no `--service-account`)
  fails at the first step that reads the source. Pass the flag; do not grant
  that account roles to make it go away, since VMs run as it too.
- **`--tag` with `--service-account` fails** with `FAILED_PRECONDITION:
  invalid bucket "<number>.cloudbuild-logs.googleusercontent.com"`. There is
  no flag that sets the logging option, so use the script's build config.
- **`--service-account` takes the full resource form.** The bare email fails
  with `Failed to parse resource name`.
- **`--default-buckets-behavior=regional-user-owned-bucket`** makes gcloud
  create `gs://<project>_<region>_cloudbuild`, which the location policy
  accepts, but the build account cannot read it. Use the script's bucket.

## Cost

Builds bill by the build-minute beyond Cloud Build's free tier, on the default
machine type. The bucket and the repository bill for what they store, which
for a sandbox's test images is pennies against the monthly budget. Nothing
here runs when no build is.
