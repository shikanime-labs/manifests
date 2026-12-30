---
name: monitoring-authoring
description: Use when adding or editing an alert (VMRule), a metrics scrape, a probe or a Grafana dashboard for an app or the fleet in this repo.
version: 0.1.0
author: Automata
license: Apache-2.0
platforms: [linux, macos]
metadata:
  hermes:
    tags: [victoriametrics, vmrule, alerting, grafana, nishir]
    related_skills:
      - manifest-authoring
      - exposure-authoring
---

# Monitoring

Every app that reports a signal ships its monitoring in the same change, in
`apps/<app>/components/monitoring`. Copy `apps/llama-cpp/components/monitoring`:

| File | Holds |
| --- | --- |
| `vmservicescrape.yaml` | The scrape, with the namespace of the app |
| `netpol.yaml` | vmagent may reach the metrics port, nothing else |
| `vmrule.yaml` | The alerts |
| `kustomization.yaml` | `kind: Component`, sorted list |

The overlay adds the component. Alerts for the whole fleet are in
`configs/victoria-metrics/overlays/nishir/vmrule.yaml` and explained in
`docs/fleet-alerting.md`: update both.

## Write an alert

1. Run the query first in Grafana or vmui. It must return a series now. Never
   write an alert on a metric that nothing reports: it stays silent forever.
2. Name the group after the app, without a suffix.
3. Set `for:`, so that a restart does not fire it.
4. Set `labels.severity`. Use `critical` only when somebody must act now.
5. Write `annotations.summary` as what to do, not only what broke.
6. A rule on logs needs `type: vlogs` on its group.

Two alerts always exist for an app with metrics: it is down
(`up{job="<app>"} == 0`) and its own worst failure.

## Dashboards

Dashboards live in `shikanime-labs/dashboards`, not here. Change it there,
release a tag, then raise the URL in the `GrafanaDashboard` object here. Prefer
the official dashboard of a project. Every panel must show data on nishir.

## Pitfalls

- The port name in the network policy is the one of the container. The port
  name in the scrape is the one of the Service.
- Two scrapes that match one pod count everything twice. Drop the headless
  Service, as the model does.
- An exporter on a node must set `instance` to the node's name. Every host
  reports `127.0.0.1` otherwise.
- `kubectl top` shows percent of allocatable memory, not of installed memory.

## Verification

The target is up in vmagent, the query of every alert returns a series, and the
rule shows without an error in vmalert.
