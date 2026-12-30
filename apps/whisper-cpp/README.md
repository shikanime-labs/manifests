# whisper-cpp

[whisper.cpp](https://github.com/ggml-org/whisper.cpp) transcribing speech with
Whisper large-v3-turbo (`ggml-large-v3-turbo-q5_0.bin`, 547 MiB) on the Radeon
780M of an UM880 node (tulvash or krensha), through Vulkan. It stays off
kirvesh, whose only GPU belongs to Immich.

## Routing

The inference gateway serves it as `openai/whisper-large-latest` on
`/v1/audio/transcriptions`, then falls back to Whisper large-v3 on Albert and
openrouter. nous has no transcription endpoint.

The server handles one recording at a time and ignores the `model` field.
`--convert` runs every upload through ffmpeg, so it takes any format ffmpeg
reads. [Albert's guide][albert] lists only mp3 and wav, up to 20 MB, but it also
accepted ogg/opus and m4a on 2026-12-26.

`--language auto` detects the language when a request names none; the default
would be English.

[albert]: https://guides.ia.numerique.gouv.fr/albert-api/guides/audio-transcription

## Scheduling

The pod runs as `inference-critical`: without room on an UM880 node it can
evict apps of lower priority. While it is Pending, the gateway uses Albert.

Measured on krensha on 2026-12-26: the model and its buffers sit in the 2 GiB
of memory set aside for the GPU, outside what Kubernetes hands out. The pod used
120 MiB of normal memory after four transcriptions. The 512Mi request leaves
some room for long recordings.

## Layout

- `base/` — Deployment, headless Service, VPA. The init container downloads the
  model into an `emptyDir` each time the pod is created.
- `components/gpu/` — a claim on a whole GPU through AMD's DRA driver.
- `components/inference/` — Envoy `Backend` and `AIServiceBackend`.
- `overlays/nishir/` — UM880 node affinity without kirvesh, gateway netpol.
- `overlays/nishir-tailnet/` — five-key label set.

The server has no metrics endpoint, so it ships no scrape or alert of its own.
It has no TLS either.
