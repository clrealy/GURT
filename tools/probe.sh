h() { echo "== $1"; curl -sL -m 25 -o /tmp/o -w '%{http_code} %{size_download} %{content_type} %{url_effective} %{remote_ip}\n' "$1"; head -c ${2:-300} /tmp/o | tr -d '\000' | head -20; echo; }
f=$(curl -sL https://download.opensuse.org/tumbleweed/repo/oss/repodata/repomd.xml | grep -oE 'repodata/[^"]*primary.xml[^"]*')
for b in https://downloadcontent.opensuse.org https://downloadcontentcdn.opensuse.org https://cdn.opensuse.org https://mirrorcache.opensuse.org https://mirrorcache-us.opensuse.org https://ftp.gwdg.de/pub/opensuse https://mirrors.kernel.org/opensuse https://provo-mirror.opensuse.org https://ftp2.nluug.nl/os/Linux/distr/opensuse; do
  curl -sIL -m 20 -o /dev/null -w "$b repomd %{http_code}  " $b/tumbleweed/repo/oss/repodata/repomd.xml; curl -sIL -m 20 -o /dev/null -w "primary %{http_code} %{url_effective}\n" $b/tumbleweed/repo/oss/$f
done
echo "== obs"
h 'https://api.opensuse.org/public/source' ; h 'https://api.opensuse.org/public/source/home:alice'; h 'https://api.opensuse.org/public/source/games?view=info' 700; h 'https://api.opensuse.org/public/build/games' 500
h 'https://api.opensuse.org/search/published/binary/id?match=%40name%3D%27htop%27'; h 'https://api.opensuse.org/public/binary_rpms'
h 'https://build.opensuse.org/search?search_text=htop&search_for=0' 200; grep -oE 'href="/package/show/[^"]*"' /tmp/o | head -5
h 'https://build.opensuse.org/project/autocomplete_projects?term=home' 400
h 'https://build.opensuse.org/project' 200
h 'https://software.opensuse.org/search?q=htop' 300; grep -oE 'href="/package/[^"]*"' /tmp/o | head
h 'https://software.opensuse.org/explore' 100
h 'https://download.opensuse.org/repositories/' 1500; grep -c '<a ' /tmp/o
h 'https://download.opensuse.org/repositories/?json' 300
h 'https://downloadcontent.opensuse.org/repositories/' 500; wc -c /tmp/o; grep -c '<a ' /tmp/o
h 'https://downloadcontent.opensuse.org/repositories/home:/' 300; grep -c '<a ' /tmp/o
h 'https://downloadcontent.opensuse.org/ls-lR.gz' 100
h 'https://download.opensuse.org/repositories/games/openSUSE_Tumbleweed/repodata/repomd.xml' 100
echo "== nix"
for u in https://channels.nixos.org/nixpkgs-unstable/packages.json.br https://channels.nixos.org/nixos-unstable/packages.json.br; do curl -sIL -m 20 $u | grep -iE '^(HTTP|content-|location)'; done
curl --version | head -3
curl -sL --compressed -o /tmp/n.json -w '%{size_download} %{time_total}\n' https://channels.nixos.org/nixpkgs-unstable/packages.json.br; ls -la /tmp/n.json; head -c 700 /tmp/n.json; echo
python3 - <<'P'
import json,gzip,io
d=json.load(open('/tmp/n.json')); p=d['packages']; print(len(p)); k=list(p)[1000]; print(k, json.dumps(p[k])[:900])
o="".join("\t".join([a,str(x.get('version','')),"closed" if x.get('meta',{}).get('unfree') else "free",str(x.get('meta',{}).get('description','')).replace("\t"," ").replace("\n"," ")])+"\n" for a,x in p.items())
print(len(o), len(gzip.compress(o.encode())))
P
echo "== others"
for u in https://aur.archlinux.org/packages.gz https://aur.archlinux.org/packages-meta-v1.json.gz https://formulae.brew.sh/api/formula.json https://appimage.github.io/feed.json https://f-droid.org/repo/index-v1.jar https://f-droid.org/repo/index-v2.json https://raw.githubusercontent.com/nix-community/nur-search/master/data/packages.json https://flathub.org/api/v2/appstream; do curl -sIL -m 20 -o /dev/null -w "%{http_code} %header{content-length} $u\n" "$u"; done
