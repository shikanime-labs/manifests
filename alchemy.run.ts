import * as Alchemy from "alchemy";
import { adopt } from "alchemy/AdoptPolicy";
import * as RemovalPolicy from "alchemy/RemovalPolicy";
import * as Cloudflare from "@alchemy.run/cloudflare";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import {
  HetznerBucket,
  HetznerBucketProvider,
} from "./infra/hetzner-bucket.ts";

// Cloudflare only stores the stack's state.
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

    return {
      cnpgBackups: {
        bucket: cnpgBackups.name,
        endpoint: cnpgBackups.endpoint,
      },
    };
  }),
);
