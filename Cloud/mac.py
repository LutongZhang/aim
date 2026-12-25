"""Session-only private LAN relay. No API keys or photos written to disk."""
import getpass, hashlib, ipaddress, re, os, secrets, shutil, ssl, subprocess, tempfile
from pathlib import Path
from http.server import ThreadingHTTPServer
import server
import urllib.request, urllib.error

def address():
    for interface in ("en0","en1","en2"):
        result=subprocess.run(["/usr/sbin/ipconfig","getifaddr",interface],capture_output=True,text=True)
        addr=result.stdout.strip()
        if result.returncode or not addr:
            out=subprocess.run(["/sbin/ifconfig",interface],capture_output=True,text=True)
            m=re.search(r"\binet ([0-9.]+)",out.stdout)
            if not m: continue
            addr=m.group(1)
        ip=ipaddress.ip_address(addr)
        if any(ip in ipaddress.ip_network(n) for n in ["192.168.0.0/16","10.0.0.0/8","172.16.0.0/12","100.64.0.0/10"]):
            return str(ip)
    raise SystemExit("未找到可用的局域网 IPv4，请在 Mac 上连接 Wi-Fi。")

def identity(folder,ip):
    cfg=folder/"tls.cnf"
    cfg.write_text(f"""[req]
prompt=no
distinguished_name=dn
x509_extensions=ext
[dn]
CN=Aim Local
[ext]
subjectAltName=IP:{ip}
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
""")
    cert,key=folder/"server.pem",folder/"private.pem"
    subprocess.run([shutil.which("openssl") or "/usr/bin/openssl","req","-new","-x509","-sha256","-nodes","-days","2","-newkey","rsa:2048","-config",str(cfg),"-keyout",str(key),"-out",str(cert)],check=True,capture_output=True)
    ctx=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.minimum_version=ssl.TLSVersion.TLSv1_2
    ctx.load_cert_chain(cert,key)
    return ctx,hashlib.sha256(ssl.PEM_cert_to_DER_cert(cert.read_text())).hexdigest()

class Local(server.Handler):
    def setup(self):
        self.request.settimeout(12)
        self.request=self.server.ctx.wrap_socket(self.request,server_side=True)
        super().setup()

def main():
    ip=address()
    with tempfile.TemporaryDirectory() as tmp:
        ctx,pin=identity(Path(tmp),ip)
    print("Aim · OpenAI  |  配对地址",ip)
    if not os.isatty(0): raise SystemExit("请在终端启动")
    key=os.environ.get("OPENAI_API_KEY") or getpass.getpass("输入 OpenAI API Key（不回显）：").strip()
    if not key.startswith("sk-") or not key.isascii() or any(ch.isspace() for ch in key):
        raise SystemExit("没有可用的 OpenAI API Key。")
    server.MODELS={"openai":server.MODELS["openai"]}
    model=server.MODELS["openai"][0]
    print("检查模型访问权限（不发送照片）",model)
    request=urllib.request.Request("https://api.openai.com/v1/models/"+model,headers={"Authorization":"Bearer "+key})
    try:
        with urllib.request.build_opener(server.NoRedirect).open(request,timeout=12) as response:
            print("模型查询成功，实际推理额度需调用时确认。")
    except urllib.error.HTTPError as e:
        if e.code==401: raise SystemExit("OpenAI 拒绝了密钥，请核对后重新启动。")
        print("模型查询返回 HTTP",e.code,"，请检查项目权限。受限密钥可能仅允许调用 Responses。")
    except OSError:
        raise SystemExit("无法连接 OpenAI，请先检查 Mac 的网络及证书。")
    with ThreadingHTTPServer((ip,8765),Local) as srv:
        srv.ctx=ctx
        srv.handle_error=lambda *args: None
        token=secrets.token_hex(24)
        os.environ["AIM_TOKEN"]=token
        os.environ["OPENAI_API_KEY"]=key
        print("在自己的 iPhone 上点「AI 主动构图」，粘贴下面的配对串。仅本次服务有效，请勿分享。")
        print(f"aim1:{ip}:{pin}:{token}")
        print("保持窗口打开。按 Control+C 结束本次服务。")
        try: srv.serve_forever()
        except KeyboardInterrupt: pass
if __name__=="__main__":main()
