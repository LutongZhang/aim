"""Explicit live run: send only already-prepared locked-subject requests. No retries."""
import argparse
import concurrent.futures as futures
import json
import os
from pathlib import Path
import time
import urllib.error
import urllib.request

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None

def run(folder):
    key = os.environ.get("OPENAI_API_KEY")
    if not key:
        raise SystemExit("OPENAI_API_KEY 未配置，没有发送图片。")
    inputs = sorted(folder.glob("*-request.json"))
    if not inputs or not any((folder/n).exists() for n in ("prepared.json","discovery-prepared.json")):
        raise SystemExit("请先运行 --tap-ai-prepare。")
    if list(folder.glob("*-transport.json")):
        raise SystemExit("此目录已有调用记录；请使用新目录，避免重复付费。")
    def send(path):
        prefix = path.name[:2]
        req = urllib.request.Request("https://api.openai.com/v1/responses", data=path.read_bytes(),
                                     headers={"Content-Type":"application/json","Authorization":"Bearer "+key})
        start = time.monotonic()
        meta = {"http":0}
        try:
            try:
                response = urllib.request.build_opener(NoRedirect()).open(req,timeout=60)
            except urllib.error.HTTPError as exc:
                response = exc
            with response as stream:
                meta.update(http=stream.status,requestID=stream.headers.get("x-request-id",""))
                raw = stream.read()
            if meta["http"] == 200:
                (folder/(prefix+"-response.json")).write_bytes(raw)
                obj = json.loads(raw)
                meta.update(responseModel=obj.get("model"),responseID=obj.get("id"),usage=obj.get("usage",{}),status=obj.get("status"))
            else:
                # Provider error messages may echo input or credential fragments.
                try: error = json.loads(raw).get("error",{})
                except ValueError: error = {}
                known = {"invalid_api_key","invalid_json_schema","model_not_found","insufficient_quota","rate_limit_exceeded","unsupported_country_region_territory","invalid_image","invalid_request_error"}
                code = error.get("code") or error.get("type")
                meta["error"] = code if code in known else "provider_error"
                (folder/(prefix+"-response.json")).write_text(json.dumps({"error":{"code":meta["error"]}}))
        except (OSError,ValueError) as exc:
            meta["error"] = type(exc).__name__
        meta["seconds"] = round(time.monotonic()-start,2)
        (folder/(prefix+"-transport.json")).write_text(json.dumps(meta,indent=2))
        print(prefix,meta["http"],meta.get("status",meta.get("error")),meta["seconds"],flush=True)
        return meta
    # Smoke-test the two clicks on the same parking photo before spending on the rest.
    first = [p for p in inputs if p.name[:2] in ("07","08")]
    rest = [p for p in inputs if p not in first]
    with futures.ThreadPoolExecutor(max_workers=3) as pool:
        for batch in [first]+[rest[i:i+3] for i in range(0,len(rest),3)]:
            if not batch: continue
            results = list(pool.map(send,batch))
            if any(m["http"] in (400,401,403,404,429) for m in results) or all(m["http"]!=200 for m in results):
                raise SystemExit("传输受阻；已保留这批结果，后续图片未发送。")

if __name__ == "__main__":
    cli=argparse.ArgumentParser()
    cli.add_argument("--live",action="store_true",required=True,help="发送图片，并可能产生 API 费用")
    cli.add_argument("directory",type=Path)
    run(cli.parse_args().directory)
