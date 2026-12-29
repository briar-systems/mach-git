#!/bin/bash
# a git server over TLS and HTTP/2 on this runner: macOS's own apache and git http-backend
set -euo pipefail
root=$1
mkdir -p "$root/repos" "$root/logs"
git clone -q --mirror https://github.com/briar-systems/mach-std "$root/repos/mach-std"
git -C "$root/repos/mach-std" config uploadpack.allowFilter true
git -C "$root/repos/mach-std" config uploadpack.allowAnySHA1InWant true
git -C "$root/repos/mach-std" config http.receivepack false
touch "$root/repos/mach-std/git-daemon-export-ok"
cd "$root"
cat > ext.cnf <<X
basicConstraints=critical,CA:FALSE
subjectAltName=DNS:localhost
keyUsage=critical,digitalSignature
extendedKeyUsage=serverAuth
X
cat > ca.cnf <<X
[req]
distinguished_name=dn
x509_extensions=v3
prompt=no
[dn]
CN=scratch ca
[v3]
basicConstraints=critical,CA:TRUE
keyUsage=critical,keyCertSign,cRLSign
subjectKeyIdentifier=hash
X
openssl ecparam -name prime256v1 -genkey -noout -out ca.key
openssl req -x509 -new -key ca.key -sha256 -days 30 -config ca.cnf -out ca.pem
openssl ecparam -name prime256v1 -genkey -noout -out leaf.key
openssl req -new -key leaf.key -subj "/CN=localhost" -out leaf.csr
openssl x509 -req -in leaf.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 20 -sha256 -extfile ext.cnf -out leaf.pem
m=/usr/libexec/apache2
[ -d $m ] || m=/usr/lib/apache2/modules
{
  for x in mpm_event:mod_mpm_event unixd:mod_unixd authz_core:mod_authz_core env:mod_env setenvif:mod_setenvif \
      alias:mod_alias cgid:mod_cgid log_config:mod_log_config ssl:mod_ssl http2:mod_http2 socache_shmcb:mod_socache_shmcb; do
    # some builds have a module built in
    [ -f "$m/${x#*:}.so" ] && echo "LoadModule ${x%%:*}_module $m/${x#*:}.so"
  done
  cat <<X
ServerRoot "$root"
ServerName localhost
Listen 127.0.0.1:8443
Listen [::1]:8443
PidFile "$root/logs/httpd.pid"
ScriptSock "$root/logs/cgisock"
ErrorLog "$root/logs/error.log"
LogFormat "%t %{remote}p %H \"%r\" %>s %B %D" t
CustomLog "$root/logs/access.log" t
Protocols h2 http/1.1
SSLEngine on
SSLCertificateFile "$root/leaf.pem"
SSLCertificateKeyFile "$root/leaf.key"
SetEnv GIT_PROJECT_ROOT "$root/repos"
SetEnv GIT_HTTP_EXPORT_ALL 1
SetEnvIf Git-Protocol "(.*)" GIT_PROTOCOL=\$1
ScriptAlias /git/ "$(git --exec-path)/git-http-backend/"
<Directory />
  Require all granted
</Directory>
X
} > httpd.conf
httpd=$(command -v httpd || command -v apache2)
"$httpd" -f "$root/httpd.conf" -k start || { cat logs/error.log; exit 1; }
sleep 2
curl --fail -sS --cacert ca.pem -o /dev/null -w 'http/%{http_version} %{http_code}\n' \
  -H 'git-protocol: version=2' 'https://localhost:8443/git/mach-std/info/refs?service=git-upload-pack' \
  || { cat logs/error.log; exit 1; }
