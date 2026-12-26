curl -sL 'https://download.opensuse.org/repositories/?json' | head -c 6000; echo
curl -sL 'https://download.opensuse.org/repositories/games/?json' | head -c 1500; echo
curl -sL 'https://download.opensuse.org/repositories/multimedia:/?json' | head -c 800; echo
curl -sL 'https://downloadcontent.opensuse.org/repositories/games/openSUSE_Tumbleweed/repodata/repomd.xml' | head -c 300; echo
time python3 tools/gen-lists.py /tmp/l nixpkgs; time python3 tools/gen-lists.py /tmp/l obs
for f in /tmp/l/*; do echo "$f"; zcat $f | shuf -n 12 --random-source=<(yes) ; done; zcat /tmp/l/obs.tsv.gz | grep -E '/(htop|vlc|0ad|telegram-desktop)	'; zcat /tmp/l/obs.tsv.gz | cut -f3 | tr , '\n' | sort | uniq -c | sort -rn | head -40
