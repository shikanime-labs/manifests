"""Serve the Whisper API that Bazarr calls on top of a whisper.cpp server.

Bazarr posts the whole soundtrack as raw 16 kHz mono 16-bit samples. It goes to
whisper.cpp in pieces of about five minutes, cut at quiet moments, so that other
callers get their turn between two pieces and neither side holds a whole film.
"""

import array
import http.client
import json
import os
import tempfile
import urllib.parse
import uuid
import wave
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from io import BytesIO

WHISPER = urllib.parse.urlsplit(os.environ["WHISPER_URL"])
RATE = 16000
SAMPLE_BYTES = 2
PIECE_SECONDS = 300
CUT_SECONDS = 30
DETECT_SECONDS = 30
TAIL_SECONDS = 1


def transcribe(samples, **fields):
    audio = BytesIO()
    with wave.open(audio, "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(SAMPLE_BYTES)
        wav.setframerate(RATE)
        wav.writeframes(samples)

    boundary = uuid.uuid4().hex
    parts = [
        f'--{boundary}\r\nContent-Disposition: form-data; name="{name}"'
        f"\r\n\r\n{value}\r\n".encode()
        for name, value in fields.items()
    ]
    parts += [
        f"--{boundary}\r\nContent-Disposition: form-data; "
        'name="file"; filename="audio.wav"\r\n'
        "Content-Type: audio/wav\r\n\r\n".encode(),
        audio.getvalue(),
        f"\r\n--{boundary}--\r\n".encode(),
    ]
    connection = http.client.HTTPConnection(WHISPER.hostname, WHISPER.port, timeout=900)
    try:
        connection.request(
            "POST",
            WHISPER.path,
            b"".join(parts),
            {"Content-Type": f"multipart/form-data; boundary={boundary}"},
        )
        response = connection.getresponse()
        answer = response.read()
    finally:
        connection.close()
    # whisper.cpp reports some failures with status 200 and an "error" key.
    result = json.loads(answer) if response.status == 200 else {"error": answer}
    if "error" in result:
        raise RuntimeError(f"whisper.cpp: {response.status} {result['error']}")
    return result


def quietest_cut(samples):
    """Return where to cut, in bytes: the quietest half second near the end."""
    window = RATE // 2
    values = array.array("h", samples)
    start = len(values) - CUT_SECONDS * RATE
    loudness = {
        at: sum(map(abs, values[at : at + window]))
        for at in range(start, len(values) - window + 1, window // 2)
    }
    return (min(loudness, key=loudness.get) + window // 2) * SAMPLE_BYTES


def timestamp(seconds):
    milliseconds = round(seconds * 1000)
    minutes, milliseconds = divmod(milliseconds, 60_000)
    hours, minutes = divmod(minutes, 60)
    seconds, milliseconds = divmod(milliseconds, 1000)
    return f"{hours:02}:{minutes:02}:{seconds:02},{milliseconds:03}"


def subtitles(body, start, size, language):
    lines = []
    done = 0
    piece_bytes = PIECE_SECONDS * RATE * SAMPLE_BYTES
    while done < size:
        body.seek(start + done)
        samples = body.read(min(piece_bytes, size - done))
        if done + len(samples) < size:
            samples = samples[: quietest_cut(samples)]
        offset = done / (RATE * SAMPLE_BYTES)
        result = transcribe(
            samples,
            language=language,
            response_format="verbose_json",
            no_language_probabilities="true",
            token_timestamps="false",
        )
        for segment in result["segments"]:
            if segment["start"] > len(samples) / (RATE * SAMPLE_BYTES) - TAIL_SECONDS:
                # whisper.cpp invents words for the last scrap of a recording.
                # Leave it to the next piece, which hears what follows.
                if done + len(samples) < size:
                    at = int(segment["start"] * RATE) * SAMPLE_BYTES
                    samples = samples[:at]
                break
            text = segment["text"].strip()
            if text:
                begin = timestamp(offset + segment["start"])
                end = timestamp(offset + segment["end"])
                lines.append(f"{len(lines) + 1}\n{begin} --> {end}\n{text}\n")
        done += len(samples)
    return "\n".join(lines)


class Bridge(BaseHTTPRequestHandler):
    def do_POST(self):
        url = urllib.parse.urlsplit(self.path)
        query = dict(urllib.parse.parse_qsl(url.query))
        with tempfile.TemporaryFile() as body:
            start, size = self.receive(body)
            try:
                if url.path == "/detect-language":
                    self.detect(body, start, size)
                elif url.path != "/asr":
                    self.answer(404)
                elif query.get("task") != "transcribe":
                    # large-v3-turbo can't translate: it would answer in the
                    # film's language under the name of another one.
                    self.log_error("refused task %s", query.get("task"))
                    self.answer(501)
                else:
                    text = subtitles(body, start, size, query["language"])
                    self.answer(200, text, "application/x-subrip")
            except (OSError, RuntimeError, ValueError, http.client.HTTPException) as e:
                # Bazarr reads any body as subtitles, so errors have none.
                self.log_error("%s", e)
                self.answer(502)

    def receive(self, body):
        """Store the request; return where its only part, the audio, is."""
        length = int(self.headers["Content-Length"])
        boundary = self.headers.get_boundary().encode()
        remaining = length
        while remaining:
            chunk = self.rfile.read(min(remaining, 1 << 20))
            if not chunk:
                raise ConnectionError("request ended early")
            body.write(chunk)
            remaining -= len(chunk)
        body.seek(0)
        while body.readline().strip():
            pass
        start = body.tell()
        size = length - start - len(b"\r\n--" + boundary + b"--\r\n")
        return start, size

    def detect(self, body, start, size):
        body.seek(start)
        samples = body.read(min(DETECT_SECONDS * RATE * SAMPLE_BYTES, size))
        language = transcribe(samples, detect_language="true")["language"]
        self.answer(
            200,
            json.dumps({"language_code": language, "detected_language": language}),
            "application/json",
        )

    def answer(self, status, text="", content_type="text/plain"):
        content = text.encode()
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        self.wfile.write(content)


ThreadingHTTPServer(("127.0.0.1", 9000), Bridge).serve_forever()
