#!/usr/bin/env python3
"""Probe the Authelia OIDC registration of a client from a tailnet host.

Every redirect URI registered for the client gets an authorize request and
must answer HTTP 303 with a Location free of `error=`: Authelia answers rejects
with 303 too, so `error=` in the redirect target is the failure signal. An
unknown client and an unregistered redirect URI must be rejected, otherwise the
probe cannot decide.

Exit codes: 0 every check passed, 1 a check failed, 2 the probe could not run.
"""

import argparse
import json
import pathlib
import secrets
import ssl
import sys
import urllib.error
import urllib.parse
import urllib.request

DEFAULT_CLIENT_ID = "immich"
DEFAULT_ISSUER = "https://accounts.i.shikanime.studio"
DEFAULT_REGISTRATION = (
    pathlib.Path(__file__).resolve().parent.parent
    / "overlays/nishir-tailnet/authelia/configuration.enc.yaml"
)
SCOPE = "openid email profile"
TIMEOUT = 15
USER_AGENT = "authelia-oidc-probe/1"


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def indentation(line):
    return len(line) - len(line.lstrip())


def list_items(lines, start, floor):
    values = []
    for line in lines[start:]:
        stripped = line.strip()
        if indentation(line) <= floor or not stripped.startswith("- "):
            break
        values.append(stripped[2:].strip("'\""))
    return values


def registered_redirect_uris(text, client_id):
    lines = text.splitlines()
    for index, line in enumerate(lines):
        if line.strip() != f"client_id: {client_id}":
            continue
        floor = indentation(line)
        for previous in reversed(lines[:index]):
            if previous.strip().startswith("- ") and indentation(previous) < floor:
                floor = indentation(previous)
                break
        for cursor in range(index + 1, len(lines)):
            entry = lines[cursor]
            if entry.strip() and indentation(entry) <= floor:
                break
            if entry.strip() == "redirect_uris:":
                return list_items(lines, cursor + 1, indentation(entry))
    return None


def request(opener, url):
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with opener.open(req, timeout=TIMEOUT) as response:
            return response.status, response.headers, response.read()
    except urllib.error.HTTPError as err:
        return err.code, err.headers, err.read()
    except (urllib.error.URLError, OSError) as err:
        return None, {}, str(err).encode()


def redirect_error(headers):
    location = headers.get("Location") or ""
    query = urllib.parse.parse_qs(
        urllib.parse.urlsplit(location).query, keep_blank_values=True
    )
    return query.get("error", [None])[0]


def redirect_target(headers):
    parts = urllib.parse.urlsplit(headers.get("Location") or "")
    return urllib.parse.urlunsplit((parts.scheme, parts.netloc, parts.path, "", ""))


def authorize(opener, endpoint, client_id, redirect_uri):
    query = urllib.parse.urlencode(
        {
            "client_id": client_id,
            "redirect_uri": redirect_uri,
            "response_type": "code",
            "scope": SCOPE,
            "state": secrets.token_urlsafe(16),
            "nonce": secrets.token_urlsafe(16),
        }
    )
    return request(opener, f"{endpoint}?{query}")


def report(results, as_json, code=None):
    if as_json:
        print(json.dumps(results, indent=2))
    else:
        for result in results:
            verdict = "PASS" if result["ok"] else "FAIL"
            print(
                f"{verdict} {result['check']}: {result['target']} -> {result['detail']}"
            )
    passed = sum(result["ok"] for result in results)
    summary = f"{passed}/{len(results)} checks passed"
    print(summary, file=sys.stderr if as_json else sys.stdout)
    if code is not None:
        return code
    return 0 if passed == len(results) else 1


def main():
    parser = argparse.ArgumentParser(description=(__doc__ or "").splitlines()[0])
    parser.add_argument("--issuer", action="append", help="OIDC issuer URL, repeatable")
    parser.add_argument("--client-id", default=DEFAULT_CLIENT_ID)
    parser.add_argument(
        "--registration", type=pathlib.Path, default=DEFAULT_REGISTRATION
    )
    parser.add_argument(
        "--redirect-uri", action="append", help="override the registered list"
    )
    parser.add_argument("--cafile")
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()

    if args.redirect_uri:
        redirect_uris = args.redirect_uri
    else:
        redirect_uris = registered_redirect_uris(
            args.registration.read_text(), args.client_id
        )
        if not redirect_uris:
            print(
                f"no redirect_uris registered for {args.client_id} "
                f"in {args.registration}"
            )
            return 2

    handlers = []
    if args.cafile:
        context = ssl.create_default_context(cafile=args.cafile)
        handlers.append(urllib.request.HTTPSHandler(context=context))
    opener = urllib.request.build_opener(*handlers, NoRedirect())
    results = []
    control = f"{args.client_id}-oidc-probe"
    control_uri = f"{redirect_uris[0].rstrip('/')}/oidc-probe-unregistered"

    def record(check, target, ok, detail):
        results.append(
            {"check": check, "target": target, "ok": bool(ok), "detail": detail}
        )

    for issuer in args.issuer or [DEFAULT_ISSUER]:
        origin = issuer.rstrip("/")
        status, headers, body = request(
            opener, f"{origin}/.well-known/openid-configuration"
        )
        try:
            document = json.loads(body) if status == 200 else {}
        except ValueError:
            document = {}
        if not isinstance(document, dict):
            document = {}
        issuer = document.get("issuer")
        endpoints = document.get("authorization_endpoint"), document.get("jwks_uri")
        record(
            "discovery",
            origin,
            isinstance(issuer, str)
            and issuer.rstrip("/") == origin
            and all(isinstance(e, str) and e for e in endpoints),
            f"HTTP {status} issuer={issuer}",
        )
        if not results[-1]["ok"]:
            return report(results, args.json, 2)
        authorization, jwks = endpoints
        status, headers, body = request(opener, jwks)
        try:
            keys = len(json.loads(body)["keys"]) if status == 200 else 0
        except (ValueError, KeyError, TypeError):
            keys = 0
        record("jwks", jwks, keys > 0, f"HTTP {status} keys={keys}")
        for redirect_uri in redirect_uris:
            status, headers, body = authorize(
                opener, authorization, args.client_id, redirect_uri
            )
            error = redirect_error(headers)
            record(
                "authorize",
                redirect_uri,
                status == 303 and bool(headers.get("Location")) and error is None,
                f"HTTP {status} error={error} location={redirect_target(headers)}",
            )
        for check, client_id, target in (
            ("control unknown client", control, redirect_uris[0]),
            ("control unregistered redirect_uri", args.client_id, control_uri),
        ):
            status, headers, body = authorize(opener, authorization, client_id, target)
            error = redirect_error(headers)
            expected = "invalid_client" if client_id == control else "invalid_request"
            record(check, target, error == expected, f"HTTP {status} error={error}")
    inconclusive = not all(
        result["ok"] for result in results if result["check"].startswith("control")
    )
    return report(results, args.json, 2 if inconclusive else None)


if __name__ == "__main__":
    sys.exit(main())
