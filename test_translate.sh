#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

# Translator'ı uygulamadan bağımsız derleyip çalıştırır.
swiftc -swift-version 5 -o /tmp/hizliceviri-test \
  Sources/Translator.swift Tests/TranslateTest/main.swift
/tmp/hizliceviri-test "$@"
