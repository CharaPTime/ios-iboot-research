#!/bin/bash
echo "== apt 里的 openjdk 版本 =="
apt-cache search '^openjdk-[0-9]+-jdk' 2>/dev/null | head -10
echo
apt-cache policy openjdk-21-jdk 2>/dev/null | head -5
