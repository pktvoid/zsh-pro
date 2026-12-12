#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
{
  awk '/^Package: / {name=$2} /^Version: / {v=$2} /^Architecture: / {arch=$2} /^SHA256: / {print "deb",name,v,arch,$2}' vendor/ubuntu-26.04-amd64/Packages
  awk '/https:\/\/github.com\// {url=$1; getline; print "git",url,$1}' vendor/SOURCES.txt
} | jq -Rs 'split("\n") | map(select(length>0) | split(" ")) | {
  bomFormat:"CycloneDX",specVersion:"1.5",version:1,components:map(
  if .[0]=="deb" then {type:"library",name:.[1],version:.[2],
  purl:("pkg:deb/ubuntu/"+.[1]+"@"+(.[2]|@uri)+"?arch="+.[3]+"&distro=ubuntu-26.04"),
  hashes:[{alg:"SHA-256",content:.[4]}]}
  else {type:"library",name:(.[1]|split("/")|last),version:.[2],
  externalReferences:[{type:"vcs",url:.[1]}]} end)}'
