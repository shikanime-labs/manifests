#!/bin/sh
case "$1" in
  "Password for 'https://oauth2@github.com'"*) cat /etc/forgejo-github/token ;;
  *) exit 1 ;;
esac
