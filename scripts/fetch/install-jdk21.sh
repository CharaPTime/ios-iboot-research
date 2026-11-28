#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
APT="-o Acquire::http::Proxy=$PROXY -o Acquire::https::Proxy=$PROXY"
sudo apt-get $APT install -y -qq openjdk-21-jdk-headless 2>&1 | tail -3
ls -d /usr/lib/jvm/java-21-openjdk-amd64 2>/dev/null && /usr/lib/jvm/java-21-openjdk-amd64/bin/java -version 2>&1 | head -2
