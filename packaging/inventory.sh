#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
{
  awk '/^Package: / {name=$2} /^Version: / {v=$2} /^Architecture: / {arch=$2} /^SHA256: / {print "deb",name,v,arch,$2}' vendor/ubuntu-26.04-amd64/Packages
  awk 'NR==FNR {name=substr($0,67); sub(/\.tar\.gz$/,"",name); digest[name]=$1; next}
       /^    https:\/\/github\.com\/[^/]+\/[^/]+$/ {url=$1; n=split(url,parts,"/"); getline; print "git",url,$1,digest[parts[n]]}' \
       vendor/plugins/SHA256SUMS vendor/SOURCES.txt
  awk '{print "font",substr($0,67),"3.4.0",$1}' fonts/JetBrainsMono/SHA256SUMS
  fzf=$(tar -xOzf vendor/plugins/fzf-linux-amd64.tar.gz fzf-linux-amd64/bin/fzf | sha256sum)
  printf 'golang fzf v0.76.0 %s\n' "${fzf%% *}"
  tar -xOzf vendor/plugins/fzf-linux-amd64.tar.gz fzf-linux-amd64/modules.tsv |
    awk '{print "gomod",$1,$2}'
  helper=$(tar -xOzf vendor/plugins/fzf-linux-amd64.tar.gz fzf-linux-amd64/bin/fzf-tmux | sha256sum)
  printf 'script fzf-tmux 0.76.0 %s\n' "${helper%% *}"
  native=$(tar -xOzf vendor/plugins/fzf-tab.tar.gz fzf-tab/native/aloxaf/fzftab.so | sha256sum)
  printf 'module fzftab.so %s %s\n' "$(cat packaging/version)" "${native%% *}"
} | jq -Rs 'split("\n") | map(select(length>0) | split(" ")) | {
  bomFormat:"CycloneDX",specVersion:"1.5",version:1,components:map(
  if .[0]=="deb" then {type:"library",name:.[1],version:.[2],
  purl:("pkg:deb/ubuntu/"+.[1]+"@"+(.[2]|@uri)+"?arch="+.[3]+"&distro=ubuntu-26.04"),
  hashes:[{alg:"SHA-256",content:.[4]}]}
  elif .[0]=="golang" then {type:"application",name:.[1],version:.[2],
  purl:("pkg:golang/github.com/junegunn/fzf@"+.[2]),
  hashes:[{alg:"SHA-256",content:.[3]}]}
  elif .[0]=="gomod" then {type:"library",name:.[1],version:.[2],
  purl:("pkg:golang/"+.[1]+"@"+.[2])}
  elif .[0]!="git" then {type:"file",name:.[1],version:.[2],hashes:[{alg:"SHA-256",content:.[3]}]}
  else {type:"library",name:(.[1]|split("/")|last),version:.[2],hashes:[{alg:"SHA-256",content:.[3]}],
  externalReferences:[{type:"vcs",url:.[1]}]} end)}'
