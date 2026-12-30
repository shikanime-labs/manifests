#!/usr/bin/env bash
# Moves the apps of namespace `shikanime` on nishir to their usage namespaces.
#
#   switch.sh check             read-only: prints the plan and refuses if something is not ready
#   switch.sh stop              pauses Flux, stops the apps, saves the claims
#   switch.sh move              reattaches every volume in its new namespace
#   switch.sh start <commit>    resumes Flux on the merged commit and waits
#   switch.sh verify            read-only: compares volumes and backup groups with before
#   switch.sh back              reattaches every volume in `shikanime` (then revert the PR, `start <revert commit>`)
#
# No volume or data is deleted: volumes are set to Retain before their claim goes.
# State is in $STATE; every step can be run again.
set -euo pipefail

OLD=shikanime
STATE=${STATE:-$HOME/nishir-namespace-switch}
CTX=${CTX:?set CTX to the kubectl context of nishir}
K() { kubectl --context "$CTX" "$@"; }
FLUX=flux-system
# Paused before the switch only to skip one backup: resumed with the rest.
HELD="config-longhorn"
# Volumes without a daily backup by design.
NO_DAILY="downloads-data downloads-whisparr-data movies-data music-data shows-data staging-data"

group() { # app name -> namespace
  case $1 in
    inference|gufo|llama-cpp|whisper-cpp|hermes-agent|honcho|honcho-deriver|honcho-mcp|kubernetes-mcp) echo shikanime-automata ;;
    synapse|mautrix-*) echo shikanime-chat ;;
    authelia|lldap|vaultwarden) echo shikanime-identity ;;
    forgejo|gitea-mirror) echo shikanime-forge ;;
    bazarr|copyparty|immich|immich-ml|jellyfin|lidarr|maintainerr|metatube|profilarr|prowlarr|qbittorrent|qbittorrent-cleanup|radarr|seerr|sonarr|syncthing|whisparr) echo shikanime-media ;;
    blackbox) echo monitoring-system ;;
    *) echo "" ;;
  esac
}

table() { if command -v column >/dev/null; then column -t; else cat; fi; }
die() { echo "STOP: $*" >&2; exit 1; }
say() { echo "[$(date +%H:%M:%S)] $*"; }

# kind/name<TAB>app<TAB>target, for every workload that moves
workloads() {
  K -n $OLD get sts,deploy,cronjob -o json | jq -r '.items[] | [.kind, .metadata.name] | @tsv' |
    while IFS=$'\t' read -r kind name; do
      ns=$(group "$name")
      if [ -n "$ns" ]; then printf '%s\t%s\t%s\n' "$kind" "$name" "$ns"; else echo "stays: $kind/$name" >&2; fi
    done
}

# claim<TAB>volume<TAB>target. The owner is read from the workloads that mount it.
claims() {
  jq -rn --slurpfile ws <(K -n $OLD get sts,deploy,cronjob -o json) --slurpfile ps <(K -n $OLD get pvc -o json) '
    $ws[0] as $w | $ps[0] as $p | ($w.items | map(
      . as $o | (if .kind=="CronJob" then .spec.jobTemplate.spec.template.spec else .spec.template.spec end) as $s
      | (($s.volumes // []) | map(.persistentVolumeClaim.claimName // empty | {claim:., app:$o.metadata.name})) +
        ((.spec.volumeClaimTemplates // []) | map(.metadata.name as $t
          | $p.items[] | select(.metadata.name | test("^" + $t + "-" + $o.metadata.name + "-[0-9]+$"))
          | {claim:.metadata.name, app:$o.metadata.name}))
    ) | add | unique) as $use
    | $p.items[] | .metadata.name as $n
    | [$n, (.spec.volumeName // "-"), ([$use[] | select(.claim==$n) | .app] | join(","))] | @tsv' |
    while IFS=$'\t' read -r claim vol apps; do
      local t=""
      for a in ${apps//,/ }; do
        g=$(group "$a"); [ -z "$t" ] || [ "$t" = "$g" ] || die "$claim is used from $t and $g"
        t=$g
      done
      printf '%s\t%s\t%s\t%s\n' "$claim" "$vol" "${t:--}" "${apps:--}"
    done
}

# Volumes that move and have a backup being written; Longhorn keeps those attached.
backing_up() {
  K -n longhorn-system get backups.longhorn.io -o json | jq -r '.items[]|select((.status.state//"")|IN("New","Pending","InProgress"))|(.status.volumeName//.metadata.labels["backup-volume"]//empty)' |
    sort -u | comm -12 - <(cut -f2,3 "$1" | awk -F'\t' '$2!="-"{print $1}' | sort -u)
}

check() {
  local bad=0
  K get ns $OLD >/dev/null
  say "workloads that move"; workloads | sort -k3 | table
  say "claims (claim, volume, target, used by; '-' stays where it is)"; claims | sort -k3 | table
  say "Longhorn volumes that are not healthy"
  K -n longhorn-system get volumes.longhorn.io -o json | jq -r '.items[] | select(.status.robustness=="degraded" or .status.robustness=="faulted") | .metadata.name + " " + .status.robustness' | tee "/tmp/unhealthy.$$"
  [ -s "/tmp/unhealthy.$$" ] && bad=1; rm -f "/tmp/unhealthy.$$"
  say "volumes that move and have no backup from the last 24 hours"
  claims | awk -F'\t' '$3!="-"{print $2}' | sort >"/tmp/moving.$$"
  K -n longhorn-system get volumes.longhorn.io -o json | jq -r '.items[]|select(((.status.lastBackupAt//"") as $b|$b=="" or (($b|fromdateiso8601) < (now-86400))))|[.metadata.name,(.status.lastBackupAt//"never"|if .=="" then "never" else . end),(.status.kubernetesStatus.pvcName//"")]|@tsv' |
    sort | join -t "$(printf '\t')" - "/tmp/moving.$$" >"/tmp/stale.$$"
  table <"/tmp/stale.$$"
  while IFS=$'\t' read -r vol _; do
    case " $NO_DAILY " in *" $vol "*) ;; *) bad=1 ;; esac
  done <"/tmp/stale.$$"
  rm -f "/tmp/moving.$$" "/tmp/stale.$$"
  say "backup jobs still running"
  K -n longhorn-system get jobs -o json | jq -r '.items[]|select((.status.active//0)>0)|.metadata.name' | tee "/tmp/jobs.$$"
  [ -s "/tmp/jobs.$$" ] && bad=1; rm -f "/tmp/jobs.$$"
  say "volumes that move with a backup in progress"
  claims >"/tmp/claims.$$"
  backing_up "/tmp/claims.$$" | tee "/tmp/busy.$$"
  [ -s "/tmp/busy.$$" ] && bad=1; rm -f "/tmp/claims.$$" "/tmp/busy.$$"
  say "running jobs in $OLD"
  K -n $OLD get jobs -o json | jq -r '.items[] | select((.status.active//0)>0) | .metadata.name'
  say "Flux not ready"
  K -n $FLUX get kustomizations.kustomize.toolkit.fluxcd.io -o json | jq -r '.items[] | select(.spec.suspend!=true) | select(any(.status.conditions[]?; .type=="Ready" and .status!="True")) | .metadata.name' | tee "/tmp/flux.$$"
  [ -s "/tmp/flux.$$" ] && bad=1; rm -f "/tmp/flux.$$"
  say "Flux already paused (only apps-shana and $HELD are expected)"
  K -n $FLUX get kustomizations.kustomize.toolkit.fluxcd.io -o json | jq -r '.items[] | select(.spec.suspend==true) | .metadata.name' | tee "/tmp/flux.$$"
  grep -vxE "apps-shana|$HELD" "/tmp/flux.$$" && bad=1; rm -f "/tmp/flux.$$"
  say "memory left to reserve per node (MiB)"
  jq -rn --slurpfile ns <(K get nodes -o json) --slurpfile ps <(K get pods -A -o json) '
    def mi: if .==null then 0 elif test("Ki$") then (.[:-2]|tonumber/1024) elif test("Mi$") then (.[:-2]|tonumber) elif test("Gi$") then (.[:-2]|tonumber*1024) elif test("M$") then (.[:-1]|tonumber*0.9537) elif test("m$") then 0 else (tonumber/1048576) end;
    $ns[0] as $n|$ps[0] as $p|$n.items[]|.metadata.name as $h|(.status.allocatable.memory|mi) as $a
    |([$p.items[]|select(.spec.nodeName==$h and .status.phase!="Succeeded" and .status.phase!="Failed")|.spec|(.containers+[(.initContainers//[])[]|select(.restartPolicy=="Always")])[]|.resources.requests.memory|mi]|add//0) as $u
    |([$p.items[]|select(.spec.nodeName==$h and .metadata.namespace=="shikanime" and .status.phase=="Running")|.spec.containers[]|.resources.requests.memory|mi]|add//0) as $m
    |[$h,($a-$u|floor),"free;",($m|floor),"held by shikanime"]|join(" ")' | table
  say "pods that a 'restricted' namespace would refuse"
  K label --dry-run=server --overwrite ns $OLD pod-security.kubernetes.io/enforce=restricted 2>&1 >/dev/null || true
  [ $bad = 0 ] || die "a volume is unhealthy, a daily backup is missing, a backup is running, or Flux is not ready"
  say "ready"
}

# Flux only keeps a pause set by the field manager of its own tool.
pause() {
  local k left
  for k in flux-system $(flux_list | grep -vx flux-system); do
    K -n $FLUX patch kustomizations.kustomize.toolkit.fluxcd.io "$k" --field-manager=flux --type merge -p '{"spec":{"suspend":true}}' >/dev/null
  done
  sleep "${SETTLE:-60}" # a run that had already started may still undo a pause
  paused
}
paused() {
  local left
  left=$(K -n $FLUX get kustomizations.kustomize.toolkit.fluxcd.io -o json | jq -r '.items[]|select(.spec.suspend!=true)|.metadata.name')
  [ -z "$left" ] || die "Flux is not paused for: $left"
}

flux_list() { K -n $FLUX get kustomizations.kustomize.toolkit.fluxcd.io -o json | jq -r '.items[].metadata.name'; }

attached() {
  K get volumeattachments.storage.k8s.io -o json | jq -r '.items[].spec.source.persistentVolumeName // empty' | sort -u
}

backup_groups() { # the backup job groups of every Longhorn volume
  K -n longhorn-system get volumes.longhorn.io -o json |
    jq -r '.items[]|[.metadata.name,((.metadata.labels//{})|to_entries|map(select(.key|startswith("recurring-job")))|map(.key+"="+.value)|sort|join(","))]|@tsv' | sort
}

verify() {
  say "backup groups that changed"; backup_groups | diff "$STATE/backup-groups.tsv" - || true
  say "claims not bound"; K get pvc -A -o json | jq -r '.items[]|select(.status.phase!="Bound")|.metadata.namespace+"/"+.metadata.name'
  say "volumes behind each claim that differ from before"
  while IFS=$'\t' read -r claim vol ns _; do
    [ "$ns" = - ] && continue
    [ "$(K -n "$ns" get pvc "$claim" -o jsonpath='{.spec.volumeName}' </dev/null)" = "$vol" ] || echo "$ns/$claim"
  done <"$STATE/claims.tsv"
  say "pods not ready"
  K get pods -A -o json | jq -r '.items[]|select(.metadata.namespace|startswith("shikanime"))|select(.status.phase!="Succeeded")|select(any(.status.conditions[]?;.type=="Ready" and .status!="True"))|.metadata.namespace+"/"+.metadata.name'
  say "Flux not ready"
  K -n $FLUX get kustomizations.kustomize.toolkit.fluxcd.io -o json | jq -r '.items[]|select(any(.status.conditions[]?;.type=="Ready" and .status!="True"))|.metadata.name'
}

stop() {
  mkdir -p "$STATE"; chmod 700 "$STATE"
  if [ ! -s "$STATE/claims.tsv" ]; then
    K -n $OLD get pvc -o json >"$STATE/pvc.json"
    K get pv -o json >"$STATE/pv.json"
    K -n $OLD get sts,deploy,cronjob -o json | jq '[.items[]|{kind,name:.metadata.name,replicas:.spec.replicas}]' >"$STATE/replicas.json"
    K -n $FLUX get kustomizations.kustomize.toolkit.fluxcd.io -o json | jq -r --arg h "$HELD" '.items[]|select(.spec.suspend==true)|.metadata.name|select(.!=$h)' >"$STATE/suspended-before"
    backup_groups >"$STATE/backup-groups.tsv"
    workloads >"$STATE/workloads.tsv"
    claims >"$STATE/claims.new"; mv "$STATE/claims.new" "$STATE/claims.tsv"
  fi
  say "pausing Flux (flux-system first)"
  pause
  local busy; busy=$(backing_up "$STATE/claims.tsv")
  [ -z "$busy" ] || die "a backup is in progress: $busy (Flux is paused, the apps still run)"
  say "stopping the apps"
  while IFS=$'\t' read -r kind name _; do
    case $kind in
      CronJob) K -n $OLD patch cronjob "$name" --type merge -p '{"spec":{"suspend":true}}' >/dev/null ;;
      *) K -n $OLD scale "$kind/$name" --replicas=0 >/dev/null ;;
    esac
  done <"$STATE/workloads.tsv"
  say "waiting until no pod uses a volume that moves"
  for _ in $(seq 120); do
    left=$(K -n $OLD get pods -o json | jq -r --rawfile c "$STATE/claims.tsv" '
      ($c | split("\n") | map(split("\t")) | map(select(length>2 and .[2]!="-") | .[0])) as $m
      | .items[] | select(any(.spec.volumes[]?; .persistentVolumeClaim.claimName as $x | $x and ($m | index($x)))) | .metadata.name')
    [ -z "$left" ] && break
    sleep 5
  done
  [ -z "$left" ] || die "still running: $left"
  say "waiting until Longhorn has detached every volume that moves"
  for _ in $(seq 120); do
    left=$(attached | comm -12 - <(cut -f2,3 "$STATE/claims.tsv" | awk '$2!="-"{print $1}' | sort))
    [ -z "$left" ] && { say "all stopped"; return; }
    sleep 5
  done
  die "still attached: $left"
}

# move one claim: $1 claim, $2 volume, $3 from, $4 to
move_one() {
  local claim=$1 vol=$2 from=$3 to=$4 class
  class=$(jq -r --arg c "$claim" '.items[]|select(.metadata.name==$c)|.spec.storageClassName' "$STATE/pvc.json")
  # Shikanime, 2026-12-30: music is rebuilt easily, like series and movies.
  [ "$claim" = music-data ] && [ "$to" != $OLD ] && class=longhorn-ephemeral
  if K -n "$to" get pvc "$claim" -o jsonpath='{.status.phase}' 2>/dev/null | grep -qx Bound; then
    [ "$(K -n "$to" get pvc "$claim" -o jsonpath='{.spec.volumeName}')" = "$vol" ] || die "$to/$claim is bound to another volume"
    say "$claim already in $to"; return
  fi
  K patch pv "$vol" --type merge -p '{"spec":{"persistentVolumeReclaimPolicy":"Retain"}}' >/dev/null
  [ "$(K get pv "$vol" -o jsonpath='{.spec.persistentVolumeReclaimPolicy}')" = Retain ] || die "$vol is not on Retain"
  if K -n "$from" get pvc "$claim" >/dev/null 2>&1; then
    K -n "$from" delete pvc "$claim" --wait=true --timeout=120s >/dev/null || die "$from/$claim did not go away"
  fi
  K get pv "$vol" >/dev/null || die "volume $vol is gone"
  K patch pv "$vol" --type json -p "[{\"op\":\"add\",\"path\":\"/spec/claimRef\",\"value\":{\"apiVersion\":\"v1\",\"kind\":\"PersistentVolumeClaim\",\"name\":\"$claim\",\"namespace\":\"$to\"}},{\"op\":\"add\",\"path\":\"/spec/storageClassName\",\"value\":\"$class\"}]" >/dev/null
  jq --arg c "$claim" --arg ns "$to" --arg class "$class" '.items[] | select(.metadata.name==$c)
    | {apiVersion:"v1",kind:"PersistentVolumeClaim",
       metadata:{name:$c,namespace:$ns,labels:((.metadata.labels//{})|with_entries(select(.key|startswith("kustomize.toolkit")|not)))},
       spec:{accessModes:.spec.accessModes,resources:.spec.resources,storageClassName:$class,volumeMode:.spec.volumeMode,volumeName:.spec.volumeName}}' \
    "$STATE/pvc.json" | K create -f - >/dev/null
  for _ in $(seq 30); do
    [ "$(K -n "$to" get pvc "$claim" -o jsonpath='{.status.phase}')" = Bound ] && { say "$claim -> $to"; return; }
    sleep 2
  done
  die "$to/$claim is not bound"
}

move() {
  [ -s "$STATE/claims.tsv" ] || die "run stop first"
  paused
  [ -z "$(attached | comm -12 - <(cut -f2,3 "$STATE/claims.tsv" | awk '$2!="-"{print $1}' | sort))" ] || die "a volume is attached again"
  local busy; busy=$(backing_up "$STATE/claims.tsv")
  [ -z "$busy" ] || die "a backup is in progress: $busy"
  for ns in $(cut -f3 "$STATE/claims.tsv" | sort -u | grep -vx -- -); do
    K get ns "$ns" >/dev/null 2>&1 || K create ns "$ns" >/dev/null
  done
  while IFS=$'\t' read -r claim vol ns _; do
    [ "$ns" = - ] && continue
    move_one "$claim" "$vol" $OLD "$ns" </dev/null
  done <"$STATE/claims.tsv"
  say "copying the public certificates, so none has to be ordered again"
  K -n $OLD get certificate -o json | jq -r '.items[]|select(.spec.issuerRef.name=="studio-shikanime")|[.metadata.name,.spec.secretName,(.metadata.labels["kustomize.toolkit.fluxcd.io/name"]//"")]|@tsv' |
    while IFS=$'\t' read -r _ secret ks; do
      ns=$(group "${ks#apps-}"); [ -n "$ns" ] || continue
      K get ns "$ns" >/dev/null 2>&1 || K create ns "$ns" >/dev/null
      K -n "$ns" get secret "$secret" >/dev/null 2>&1 && continue
      K -n $OLD get secret "$secret" -o json </dev/null | jq --arg ns "$ns" '{apiVersion,kind,type,data,metadata:{name:.metadata.name,namespace:$ns,labels:.metadata.labels,annotations:.metadata.annotations}}' | K create -f - >/dev/null
      say "$secret -> $ns"
    done
  say "removing the old gateways and services, whose names the new ones reuse"
  for r in gateways.gateway.networking.k8s.io services; do
    K -n $OLD get "$r" -o json | jq -r '.items[]|select(.spec.type!="ExternalName")|[.metadata.name,(.metadata.labels["kustomize.toolkit.fluxcd.io/name"]//"")]|@tsv' |
      while IFS=$'\t' read -r name ks; do
        [ -n "$(group "${ks#apps-}")" ] || continue
        K -n $OLD delete "$r" "$name" --wait=true --timeout=180s </dev/null >/dev/null; say "removed $r/$name"
      done
  done
  say "removing the old Valkeys of Authelia and Immich (sessions and queued jobs only)"
  for v in authelia immich; do
    K -n shikanime-valkey delete valkeys.hyperspike.io "$v" --ignore-not-found --wait=true --timeout=180s >/dev/null
    for _ in $(seq 36); do K -n shikanime-valkey get svc "$v" -o jsonpath='{.spec.type}' 2>/dev/null | grep -qv ExternalName || break; sleep 5; done
    K -n shikanime-valkey get svc "$v" -o jsonpath='{.spec.type}' 2>/dev/null | grep -qv ExternalName && die "the old service of Valkey $v is still there"
  done
  say "waiting for the old gateways to leave the tailnet"
  for _ in $(seq 60); do
    left=$(K -n envoy-gateway-system get svc -l gateway.envoyproxy.io/owning-gateway-namespace=$OLD -o json |
      jq -r '.items[].metadata.labels["gateway.envoyproxy.io/owning-gateway-name"]' | while read -r g; do
        K -n $OLD get gateways.gateway.networking.k8s.io "$g" >/dev/null 2>&1 </dev/null || echo "$g"; done)
    [ -z "$left" ] && { say "volumes moved"; return; }
    sleep 5
  done
  die "old gateway services still there: $left"
}

start() {
  local sha=${1:?commit}
  K -n $FLUX annotate gitrepository flux-system reconcile.fluxcd.io/requestedAt="$(date +%s)" --overwrite >/dev/null
  for _ in $(seq 60); do
    K -n $FLUX get gitrepository flux-system -o jsonpath='{.status.artifact.revision}' | grep -q "$sha" && break
    sleep 5
  done
  K -n $FLUX get gitrepository flux-system -o jsonpath='{.status.artifact.revision}' | grep -q "$sha" || die "Flux has not fetched $sha"
  resume() {
    grep -qx "$1" "$STATE/suspended-before" && return
    K -n $FLUX patch kustomizations.kustomize.toolkit.fluxcd.io "$1" --field-manager=flux --type merge -p '{"spec":{"suspend":false}}' >/dev/null
    K -n $FLUX annotate kustomizations.kustomize.toolkit.fluxcd.io "$1" reconcile.fluxcd.io/requestedAt="$(date +%s)" --overwrite >/dev/null
  }
  applied() { # waits until $1 has applied the commit
    for _ in $(seq 90); do
      K -n $FLUX get kustomizations.kustomize.toolkit.fluxcd.io "$1" -o jsonpath='{.status.lastAppliedRevision}' | grep -q "$sha" && return
      sleep 5
    done
    die "$1 has not applied $sha"
  }
  say "namespaces, rules and databases first"
  resume flux-system; applied flux-system
  for k in $(flux_list | grep -E '^infrastructure-'); do resume "$k"; done
  resume config-default; applied config-default
  for k in $(flux_list | grep -E '^config-'); do resume "$k"; done
  for k in $(flux_list | grep -E '^apps-(postgres-|.*-valkey$)'); do resume "$k"; done
  applied config-envoy-gateway
  forgejo_node() { # after `back` it runs in the old namespace again
    for ns in shikanime-forge $OLD; do K -n "$ns" get pod forgejo-0 -o jsonpath='{.spec.nodeName}' 2>/dev/null || true; done
  }
  say "Forgejo first: it only fits on nalsha"
  resume apps-forgejo
  for _ in $(seq 180); do
    [ -n "$(forgejo_node)" ] && break
    sleep 5
  done
  [ -n "$(forgejo_node)" ] || die "Forgejo has no node; the other apps are still paused"
  say "apps"
  for k in $(flux_list | grep '^apps-'); do resume "$k"; done
  say "resumed; follow with: flux get kustomizations"
}

back() {
  [ -s "$STATE/claims.tsv" ] || die "nothing to undo"
  say "pausing Flux and stopping the apps in the new namespaces"
  pause
  for ns in $(cut -f3 "$STATE/workloads.tsv" | sort -u | grep -vx monitoring-system); do
    K -n "$ns" get sts,deploy -o name | xargs -r -n1 kubectl --context "$CTX" -n "$ns" scale --replicas=0 >/dev/null
    for c in $(K -n "$ns" get cronjob -o name); do K -n "$ns" patch "$c" --type merge -p '{"spec":{"suspend":true}}' >/dev/null; done
    K -n "$ns" wait --for=delete pod --all --timeout=600s >/dev/null || true
    [ -z "$(K -n "$ns" get pods -o name)" ] || die "pods still running in $ns"
    K -n "$ns" delete gateways.gateway.networking.k8s.io --all --timeout=180s >/dev/null
  done
  K -n $OLD get svc -o json | jq -r '.items[]|select(.spec.type=="ExternalName").metadata.name' | xargs -r kubectl --context "$CTX" -n $OLD delete svc >/dev/null
  K -n shikanime-valkey delete svc immich --ignore-not-found >/dev/null
  while IFS=$'\t' read -r claim vol ns _; do
    [ "$ns" = - ] && continue
    move_one "$claim" "$vol" "$ns" $OLD </dev/null
  done <"$STATE/claims.tsv"
  say "restoring the replica counts, which Git leaves out for some apps"
  jq -r '.[]|[.kind,.name,(.replicas//"-")]|@tsv' "$STATE/replicas.json" | while IFS=$'\t' read -r kind name n; do
    grep -q "^$kind	$name	" "$STATE/workloads.tsv" || continue
    K -n $OLD get "$kind/$name" -o name >/dev/null 2>&1 </dev/null || continue
    if [ "$kind" = CronJob ]; then K -n $OLD patch cronjob "$name" --type merge -p '{"spec":{"suspend":false}}' >/dev/null </dev/null
    else K -n $OLD scale "$kind/$name" --replicas="$n" >/dev/null </dev/null; fi
  done
  say "volumes are back in $OLD; revert the pull request, then: switch.sh start <revert commit>"
}

cmd=${1:-check}; shift || true
case $cmd in check|stop|move|start|verify|back) "$cmd" "$@" ;; *) die "unknown step $cmd" ;; esac
