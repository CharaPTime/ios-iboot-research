#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
pip3 install --proxy "$PROXY" -q pymobiledevice3 2>&1 | tail -3
python3 -c 'import pymobiledevice3 as p; print("version:", p.__version__)' 2>&1 | tail -2
