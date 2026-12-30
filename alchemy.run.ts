import * as Alchemy from "alchemy";
import { adopt, Unowned } from "alchemy/AdoptPolicy";
import { isResolved } from "alchemy/Diff";
import * as Output from "alchemy/Output";
import * as Provider from "alchemy/Provider";
import * as RemovalPolicy from "alchemy/RemovalPolicy";
import { Resource } from "alchemy/Resource";
import * as Cloudflare from "@alchemy.run/cloudflare";
import { fromCredentials } from "@distilled.cloud/aws/Credentials";
import * as Endpoint from "@distilled.cloud/aws/Endpoint";
import * as s3 from "@distilled.cloud/aws/s3";
import * as Config from "effect/Config";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";

type HetznerBucketProps = {
  /** Unique across all Hetzner customers. Changing it replaces the bucket. */
  name: string;
  /** Changing it replaces the bucket. */
  location: "fsn1" | "hel1" | "nbg1";
};

type HetznerBucket = Resource<
  "Hetzner.ObjectStorage.Bucket",
  HetznerBucketProps,
  HetznerBucketProps & { endpoint: string }
>;

/**
 * A private Hetzner Object Storage bucket. Reads its S3 keys from
 * `HETZNER_S3_ACCESS_KEY_ID` and `HETZNER_S3_SECRET_ACCESS_KEY`.
 *
 * Alchemy's Hetzner provider has no buckets, and its AWS bucket always writes
 * an encryption rule that Hetzner doesn't support.
 */
const HetznerBucket = Resource<HetznerBucket>("Hetzner.ObjectStorage.Bucket");

const attributes = ({ name, location }: HetznerBucketProps) => ({
  name,
  location,
  endpoint: `https://${location}.your-objectstorage.com`,
});

const connect = (props: HetznerBucketProps) =>
  Layer.unwrap(
    Effect.gen(function* () {
      const accessKeyId = yield* Config.Redacted("HETZNER_S3_ACCESS_KEY_ID");
      const secretAccessKey = yield* Config.Redacted(
        "HETZNER_S3_SECRET_ACCESS_KEY",
      );
      return Layer.merge(
        fromCredentials({ accessKeyId, secretAccessKey }, props.location),
        Endpoint.of(attributes(props).endpoint),
      );
    }),
  );

const exists = (props: HetznerBucketProps) =>
  s3.headBucket({ Bucket: props.name }).pipe(
    Effect.as(true),
    Effect.catchTag(["NotFound", "NoSuchBucket"], () => Effect.succeed(false)),
    Effect.provide(connect(props)),
  );

const HetznerBucketProvider = () =>
  Provider.succeed(HetznerBucket, {
    stables: ["name", "location", "endpoint"],
    // Keeps `alchemy unsafe nuke` away from buckets that hold backups.
    list: () => Effect.succeed([]),
    diff: Effect.fn(function* ({ news, olds }) {
      if (!isResolved(news)) return undefined;
      return news.name !== olds.name || news.location !== olds.location
        ? { action: "replace" as const }
        : undefined;
    }),
    read: Effect.fn(function* ({ olds, output }) {
      const props = output ?? olds;
      if (!(yield* exists(props))) return undefined;
      return output ?? Unowned(attributes(props));
    }),
    reconcile: Effect.fn(function* ({ news }) {
      if (!(yield* exists(news))) {
        yield* s3
          .createBucket({
            Bucket: news.name,
            CreateBucketConfiguration: {
              LocationConstraint: news.location as s3.BucketLocationConstraint,
            },
          })
          .pipe(Effect.provide(connect(news)));
      }
      return attributes(news);
    }),
    delete: Effect.fn(function* ({ output }) {
      yield* s3.deleteBucket({ Bucket: output.name }).pipe(
        Effect.catchTag("NoSuchBucket", () => Effect.void),
        Effect.provide(connect(output)),
      );
    }),
  });

export default Alchemy.Stack(
  "manifests",
  {
    providers: Layer.merge(Cloudflare.providers(), HetznerBucketProvider()),
    state: Cloudflare.state(),
  },
  Effect.gen(function* () {
    const cnpgBackups = yield* HetznerBucket("nishir-cnpg-backups", {
      name: "shikanime-studio-nishir-cnpg-backups-4f91a83d",
      location: "nbg1",
    }).pipe(adopt(), RemovalPolicy.retain());

    const longhornBackups = yield* HetznerBucket("nishir-longhorn-backups", {
      name: "shikanime-studio-nishir-longhorn-backups-e9750005",
      location: "fsn1",
    }).pipe(adopt(), RemovalPolicy.retain());

    const { accountId } = yield* yield* Cloudflare.CloudflareEnvironment;

    const zone = yield* Cloudflare.Zone.findZoneByName({
      accountId,
      name: "shikanime.studio",
    }).pipe(Effect.orDie);
    if (!zone) return yield* Effect.die("No Cloudflare zone shikanime.studio");

    const tunnel = yield* Cloudflare.Tunnel.Tunnel("nishir-tunnel", {
      name: "nishir",
      ingress: [
        {
          hostname: "*.shikanime.studio",
          service: "https://public.envoy-gateway-system.svc.cluster.local",
          originRequest: {
            caPool: "/etc/ssl/nishir/ca.crt",
            originServerName: "public.envoy-gateway-system.svc.cluster.local",
          },
        },
        { service: "http_status:404" },
      ],
    });

    // Existing names win over the wildcard.
    yield* Cloudflare.DNS.Record("nishir-tunnel-wildcard", {
      zoneId: zone.id,
      name: "*.shikanime.studio",
      type: "CNAME",
      content: Output.interpolate`${tunnel.tunnelId}.cfargotunnel.com`,
      proxied: true,
    });

    return {
      cnpgBackups: {
        bucket: cnpgBackups.name,
        endpoint: cnpgBackups.endpoint,
      },
      longhornBackups: {
        bucket: longhornBackups.name,
        endpoint: longhornBackups.endpoint,
      },
    };
  }),
);
