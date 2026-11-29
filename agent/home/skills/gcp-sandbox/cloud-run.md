# Cloud Run in a sandbox

Short so far. Add Cloud Run's own notes as sessions find them, through the
route in the [entry skill](SKILL.md#when-the-kit-is-missing-something).

## What differs here

Building the container is Cloud Build's job, and every Cloud Build trap
applies. A source deploy (`gcloud run deploy --source`) builds through Cloud
Build as the Compute default service account unless told otherwise, and that
account holds no roles here.

## The script

No Cloud Run script yet. Build the image first:

```sh
gcp-sandbox cloud-build <region>
```

then follow [`cloud-build.md`](cloud-build.md) to build and push it.

## What it creates

Only what `cloud-build.md` lists.

## The flags to use afterwards

Deploy the image you pushed, in the same region, with
`--image <region>-docker.pkg.dev/<project>/containers/<name>`. Deploying a
built image keeps the build on the account the script set up. A source deploy
with `--build-service-account` naming that account should work too, but no
session has confirmed it yet: if one does, record it here.

## Known traps

None recorded yet.

## Cost

A service scaled to zero costs nothing while idle. Set `--max-instances` low
for anything left running: the monthly budget is small.
