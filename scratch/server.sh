#!/bin/bash
# a git server over TLS 1.3 and HTTP/2 on this runner: nginx in front of git http-backend.
# macOS's own apache speaks nothing newer than TLS 1.2
set -euo pipefail
root=$1
here=$(cd "$(dirname "$0")" && pwd)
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
cat > nginx.conf <<X
worker_processes 2;
error_log $root/logs/error.log info;
pid $root/logs/nginx.pid;
events { worker_connections 256; }
http {
  log_format t '\$msec \$remote_port \$server_protocol \$ssl_protocol "\$request" \$status \$body_bytes_sent \$request_time';
  access_log $root/logs/access.log t;
  client_body_temp_path $root/body;
  proxy_temp_path $root/proxy;
  fastcgi_temp_path $root/fastcgi;
  uwsgi_temp_path $root/uwsgi;
  scgi_temp_path $root/scgi;
  server {
    listen 127.0.0.1:8443 ssl;
    listen [::1]:8443 ssl;
    http2 on;
    server_name localhost;
    ssl_certificate $root/leaf.pem;
    ssl_certificate_key $root/leaf.key;
    ssl_protocols TLSv1.3;
    location / {
      proxy_pass http://127.0.0.1:28480;
      proxy_http_version 1.1;
      proxy_set_header Connection "";
    }
  }
}
X
nohup python3 "$here/backend.py" "$root/repos" 28480 > logs/backend.log 2>&1 &
nginx -c "$root/nginx.conf"
sleep 2
curl --fail -sS --cacert ca.pem -o /dev/null -w 'http/%{http_version} %{http_code}\n' \
  -H 'git-protocol: version=2' 'https://localhost:8443/git/mach-std/info/refs?service=git-upload-pack' \
  || { cat logs/*.log; exit 1; }
