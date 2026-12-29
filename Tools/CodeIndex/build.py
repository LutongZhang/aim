"""Rebuild the offline source index. Requires Xcode's SwiftSyntax and Python 3."""
import argparse
import ast
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "Docs"
APP = ["Aim/Camera.swift", "Aim/Composition.swift", "Aim/Photography.swift", "Aim/LocalView.swift", "Aim/Guide.swift", "Aim/Replay.swift",
       "Aim/FieldTest.swift", "Aim/FieldTrial.swift"]
# These are reading paths, not a compiler-inferred synchronous call graph.
ROUTES = [
    ("打开相机", ["App.application", "Camera.viewDidLoad", "Camera.setup", "Camera.captureOutput"]),
    ("点选红车 / 自动发现", ["Camera.selectSubject", "Camera.startPreview", "SubjectSeed.detect", "Camera.showSubject"]),
    ("稳住后推荐", ["Camera.chooseRecommendation", "Camera.recommend", "Camera.consume", "Camera.rank"]),
    ("选择模型与思考强度", ["Camera.configureOpenAI", "PhoneAI.Effort.choices", "PhoneAI.Selection.save", "Camera.prepareRequest", "PhoneAI.request"]),
    ("并发 AI 提案到方案卡", ["CompositionFrame.context", "CompositionFrame.preferredWidth", "Camera.sendScene", "Camera.startRequests", "PhoneAI.request", "CompositionFrame.cards", "CompositionBatch.receive", "Camera.receiveScene", "Camera.renderOptions"]),
    ("本地推荐 / AI 复评", ["LocalScene.select", "LocalScene.ranked", "Camera.sendReview"]),
    ("本地转向、调平与预览", ["Camera.rank", "LocalView.init", "LocalView.render", "LocalScene.plan", "MultiGuide.update", "LocalView.error"]),
    ("推荐人物站位", ["Camera.planShot", "Camera.standingOptions", "Placement.views"]),
    ("选卡、变焦、跟踪", ["Camera.pickConfirmed", "Camera.beginShot", "Camera.prepareCrop", "Scout.cropLenses", "AnchorTracker.update", "MultiGuide.update", "Camera.steer"]),
    ("普通物体失跟后找回", ["AnchorTracker.update", "ObjectTrack.measure", "SubjectSeed.foregroundBoxes", "ObjectTrack.appearance", "Camera.drawFrames"]),
    ("快门到相册", ["Camera.tap", "Camera.shoot", "Camera.captureStill", "Camera.photoOutput(_:didFinishProcessingPhoto:error:)"]),
    ("Debug 实拍记录", ["Camera.recordFieldSelection", "FieldTestController.selected", "FieldTestController.observed", "FieldTestController.capture", "Camera.tap", "FieldTestController.save", "FieldLibrary.save", "FieldTrial.archive"]),
    ("取消与过期回包", ["Camera.cancelSelection", "Camera.originalView", "Camera.revision", "Camera.stopReview"]),
    ("模拟器与实拍回放", ["Camera.replayRecommend", "Camera.replayTick", "ReplayTests.testDiscoveryAndManualIntent", "DiscoveryStudy.run", "AIStudy.evaluate"]),
]


def collect():
    files = sorted(str(p.relative_to(ROOT)) for folder in ("Aim", "AimUITests", "Cloud", "Tests", "Docs/Photography")
                   for p in (ROOT / folder).rglob("*") if p.is_file() and p.suffix in {".swift", ".py", ".sh", ".command"})
    swift = Path(subprocess.check_output(["xcrun", "--find", "swiftc"], text=True).strip())
    host = swift.parent.parent / "lib/swift/host"
    with tempfile.TemporaryDirectory() as tmp:
        binary = Path(tmp) / "symbols"
        subprocess.run(["xcrun", "--sdk", "macosx", "swiftc", "-module-cache-path", Path(tmp) / "cache", "-I", host, "-L", host,
                        "-Xlinker", "-rpath", "-Xlinker", host, "Tools/CodeIndex/symbols.swift", "-o", binary], check=True)
        rows = json.loads(subprocess.check_output([binary, *(p for p in files if p.endswith(".swift"))]))
    for file in (f for f in files if f.endswith(".py")):
        def walk(nodes, owner=""):
            for n in nodes:
                if not isinstance(n, (ast.ClassDef, ast.FunctionDef, ast.AsyncFunctionDef)):
                    continue
                cls = isinstance(n, ast.ClassDef)
                name = owner + n.name
                rows.append(dict(file=file, name=name, kind="class" if cls else "def", line=n.lineno, end=n.end_lineno))
                if cls:
                    walk(n.body, name + ".")
        walk(ast.parse(Path(file).read_text()).body)
    return files, sorted(rows, key=lambda r: (r["file"], r["line"], r["name"]))


def render(files, rows):
    def link(r, label=None):
        return f"[{label or r['name']}](../{r['file']}#L{r['line']})"
    def lookup(name):
        hits = [r for r in rows if r["name"] == name or r["name"].partition("(")[0] == name]
        if len(hits) != 1:
            raise ValueError(f"Reading path needs a unique declaration: {name}: {hits}")
        return link(hits[0], name)
    lines = ["# Aim 源码索引", "", "从功能入口往下读，或搜索类型名、方法名、状态变量名。",
             f"覆盖 {len(files)} 个源码与脚本文件，定位到 {len(rows)} 个声明。"
             "Swift 取自语法树，含扩展和模拟器条件分支；Python 收录类、函数、方法；Shell 提供文件入口。"
             "不收录函数内局部符号、照片、测试产物和索引工具自身。", "",
             "[相机流程图](Photography/camera-flow.md) · [机器可读索引](code-index.json)", "",
             "## 按功能跳转", "", "箭头表示建议阅读顺序；跨帧、队列和网络的步骤不一定直接互调。", "",
             "| 想看什么 | 从左到右阅读 |", "| --- | --- |"]
    for title, names in ROUTES:
        lines.append("| " + title + " | " + " → ".join(map(lookup, names)) + " |")
    lines.extend(["", "## 常用状态", "", "| 符号 | 看它能回答什么 |", "| --- | --- |"])
    for name, note in [("Camera.selectedSubject","当前白框属于谁？"), ("SubjectSeed.userSelected","这是谁选的：用户还是自动扫描？"),
                       ("Camera.pending","哪次推荐正在等待稳定帧？"), ("Camera.revision","这次异步结果还属于当前操作吗？"),
                       ("PhotoPlan.subjectIds","这张 AI 卡要求拍哪几个主体？"), ("Camera.steering","当前执行的是哪个镜头和取景目标？")]:
        lines.append(f"| {lookup(name)} | {note} |")
    lines.extend(["", "## 按文件查声明", "", "按文件展开；方法保留参数标签，同名回调可分别定位。", ""])
    for file in APP + [f for f in files if f not in APP]:
        group = [r for r in rows if r["file"] == file]
        lines.extend([f"### [{file}](../{file})", ""])
        if group:
            lines.extend([f"<details><summary>{len(group)} 个声明</summary>", "", "| 行 | 类型 | 声明 |", "| ---: | --- | --- |"])
            lines.extend(f"| {r['line']} | {r['kind']} | {link(r)} |" for r in group)
            lines.extend(["", "</details>", ""])
        else:
            lines.extend(["从文件顶部读顺序执行的脚本或测试入口。", ""])
    lines.extend(["## 更新", "", "在仓库根目录执行：", "", "```sh", "python3 Tools/CodeIndex/build.py",
                  "python3 Tools/CodeIndex/build.py --check", "```", ""])
    data = {"files": files, "symbols": [{k: r[k] for k in ("file", "name", "kind", "line", "end")} for r in rows]}
    return {"CODE_INDEX.md": "\n".join(lines), "code-index.json": json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n"}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    os.chdir(ROOT)
    files, rows = collect()
    for name, value in render(files, rows).items():
        path = OUT / name
        if args.check:
            if not path.exists() or path.read_text() != value:
                raise SystemExit(f"过期或缺少 {path.name}；请重新生成。")
        else:
            path.write_text(value)
    print(f"{'已校验' if args.check else '已生成'}：{len(files)} 个文件，{len(rows)} 个声明。")
