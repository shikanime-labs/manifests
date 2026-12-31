---
name: exposure-authoring
description: Use when giving an app a web address, choosing its gateway, adding sign-in, or opening a network path between apps or namespaces.
version: 0.1.0
author: Automata
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [gateway, httproute, netpol, oidc, tailscale, nishir]
    related_skills:
      - manifest-authoring
      - overlay-authoring
---

# Addresses, Gateways and Network Paths

## Choose the gateway

| The app | Gateway |
| --- | --- |
| Web only, every member may open it | The shared `nishir` gateway |
| Extra ports (SSH, TCP, UDP) | Its own |
| Only some members, or machines, may reach it | Its own |
| Open to the internet through Tailscale Funnel | Its own, always |

Never put a Funnel app on the shared gateway. Tailscale forwards the visitor's
`Host` header, so a stranger could reach every app behind it.

When you are not sure who may open the app, stop and ask.

## Add an app to the shared gateway

Copy `apps/metatube`:

1. `base/httproute.yaml` holds two routes: `<app>` with the backend, and
   `<app>-redirect` from HTTP to HTTPS. No hostname and no parent in base.
2. The `nishir` overlay adds, per route, the hostname
   `<app>.i.shikanime.studio` and the parent `nishir` in namespace `shikanime`,
   with `sectionName: https`, or `http` for the redirect.
3. The namespace of the app must be in `allowedRoutes` of
   `configs/envoy-gateway/overlays/nishir/gateway.yaml`.
4. Nothing else: no certificate, no Gateway, no DNS record. The wildcard
   certificate and external-dns cover it.

An app with its own gateway also needs its name in the CoreDNS list of
`modules/nixos/profiles/nishir.nix` in `shikanime-labs/machines`. Without that,
pods reach the shared gateway instead. Models: `apps/forgejo`, `apps/synapse`.

## Requests that take long

Envoy ends a request after 15 seconds by default. An app with slow searches,
uploads or streams sets a longer limit on its rule. Model:
`apps/prowlarr/components/oidc/httproute.yaml`.

```yaml
timeouts:
  request: 120s
```

## Sign-in

- An app that supports OIDC uses its own client, with issuer
  `https://accounts.i.shikanime.studio`.
- An app without it gets a `SecurityPolicy` in `components/oidc`. Copy
  `apps/maintainerr/components/oidc`.
- Machine callers can't follow a browser sign-in. Give them a separate route
  that requires the API key header, as that component does.
- Every client is also declared in the encrypted Authelia configuration of
  `apps/authelia/overlays/nishir`.

## TLS inside the cluster

When the app can serve TLS itself, mount a certificate from the ClusterIssuer
`nishir` and add a `BackendTLSPolicy`. Do not add a proxy only for TLS.

Apps that call others over TLS need the cluster's authority: set
`SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt` for Python and
`NODE_EXTRA_CA_CERTS=/etc/ssl/certs/ca-certificates.crt` for Node.

## Addresses between apps

Callers inside the cluster use the full name:
`<service>.<namespace>.svc.cluster.local`. Keep `*.i.shikanime.studio` only for
links that a browser opens, the OIDC issuer, and probes that test the public
path. The certificate of the called app must list the full name.

## Network policies

Every `shikanime-*` namespace refuses incoming traffic by default, except from
the gateways and from what a policy allows. To open a path:

| The caller | Where the rule goes |
| --- | --- |
| Same namespace | `netpol.yaml` in the base of the called app |
| Another namespace, one app calls one app | The called app: `namespaceSelector` and `podSelector` in one `from` entry |
| Several apps of another namespace | `configs/default/overlays/nishir/netpol.yaml` |
| vmagent, for metrics | `components/monitoring/netpol.yaml` of the app |

- Two selectors in one `from` item mean both must match. Two items mean either
  one is enough. Mixing these up opens the app to a whole namespace.
- Name the port. The name is the one of the container.
- A policy that limits outgoing traffic must allow DNS and the cluster DNS
  service address, or nothing resolves.

## Pitfalls

- Removing a route deletes its DNS record. Phones can remember "not found" for
  up to 30 minutes.
- Tailscale tags apply when a device is created. Changing the annotation of an
  existing one may do nothing: check the tags in the admin console.
- `kubectl port-forward` ignores network policies. It proves nothing about
  them. Test from a pod of the calling app.
- Rolling Authelia can make Envoy refuse the `SecurityPolicy` objects for a
  while, and apps then answer 500. Check them all afterwards:
  `kubectl get securitypolicies -A`.
- Envoy reads `%` in the body of an `HTTPRouteFilter` as a formatting command
  and refuses the whole route configuration of the gateway. Write none, not
  even in an escaped address.
- The tailnet policy is in `shikanime-labs/tailnet`, not here.

## Verification

`kubectl -n <namespace> get httproute <app> -o yaml` shows `Accepted=True` and
`ResolvedRefs=True`, the address answers, and an app that must not have access
gets no answer.
