#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36'
P='Keys:BrightonMaps_10B329_(iPad3,4)'
E=$(python3 -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1]))" "$P")

for u in \
  "https://theapplewiki.com/index.php?title=$E&action=raw" \
  "https://theapplewiki.com/w/index.php?title=$E&action=raw" \
  "https://theapplewiki.com/rest.php/v1/page/$E" \
  "https://theapplewiki.com/w/api.php?action=parse&page=$E&prop=wikitext&format=json"
do
  code=$(curl -sL -o /tmp/t.out -m 60 -x "$PROXY" -A "$UA" \
    -H 'Accept: */*' -H 'Accept-Language: en-US,en;q=0.9' -w '%{http_code}' "$u")
  echo "$code $(stat -c%s /tmp/t.out)  $u"
  head -c 150 /tmp/t.out | tr '\n' ' '; echo; echo
done
