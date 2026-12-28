# opentelemetry-collector

Receives OTLP from nishir's apps and passes it on: metrics to VictoriaMetrics,
traces to [VictoriaTraces](../victoria-traces). Logs don't go through it, because
`VLAgent` already collects what every pod prints.

To send telemetry from an app:

1. Add its namespace to `overlays/nishir/netpol.yaml`.
2. Set `OTEL_EXPORTER_OTLP_ENDPOINT` to
   `http://opentelemetry-collector.monitoring-system:4318` for HTTP, or port 4317
   for gRPC.

Metrics get Prometheus names: a counter `hakurei.commands` becomes
`hakurei_commands_total`.
