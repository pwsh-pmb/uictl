#!/bin/bash
# -*- coding: utf-8, tab-width: 2 -*-
UICTL_REPODIR="$(dirname -- "$(readlink -f -- "$BASH_SOURCE")")"
exec -a uictl pwsh -NoLogo -ExecutionPolicy RemoteSigned \
  -File "$UICTL_REPODIR"/lib/__cli__.ps1 "$@"; exit $?

# … or just pwsh __cli__.ps1 Optional-Command
