"""Evaluate fixture annotations independently of the app's guidance scores."""
import json
import math
import operator
import sys
from pathlib import Path

root = Path(__file__).parent
data = json.loads(Path(sys.argv[1]).read_text())
cases = json.loads((root / 'cases.json').read_text())
paths = {Path(p).stem: p for p in json.loads((root / 'assets.json').read_text())}
if set(data) != set(paths) or set(data) != {c[1] for c in cases}:
    raise ValueError("素材、实测数据、用例覆盖范围不一致")
if len(set(c[0] for c in cases)) != len(cases):
    raise ValueError("用例编号重复")


def iou(a, b):
    def area(r):
        return max(0, r[2]-r[0]) * max(0, r[3]-r[1])
    common = area([max(a[0], b[0]), max(a[1], b[1]), min(a[2], b[2]), min(a[3], b[3])])
    return common / (area(a) + area(b) - common)


def measure(sample, rule, arg=None):
    frames = sample['frames']
    f = frames[0]
    plans = f.get('plans', [])
    if rule.startswith('rate.'):
        key = rule.split('.')[1]
        return sum(bool(frame.get(key)) for frame in frames) / len(frames)
    if rule == 'recovery':
        return sample[rule]
    if rule in ('face', 'person', 'cat', 'dog', 'lines'):
        return len(f[rule])
    if rule == 'style':
        return f.get(rule)
    if rule == 'eyes':
        return bool(f.get(rule))
    if rule == 'eyeError':
        return math.dist(f['eyes'], arg) if f.get('eyes') else None
    if rule == 'iou':
        return iou(f['box'], arg) if f.get('selected') == f.get('primary') == 'object' else None
    if rule == 'contains':
        return bool(plans) and all(l <= arg[0] and t <= arg[1] and r >= arg[2] and b >= arg[3]
                                   for l, t, r, b in (p['rect'] for p in plans))
    if rule == '中心构图':
        return sum(p['name'] == rule for p in plans)
    if rule in ('thirdX', 'thirdY', 'centerX'):
        name = '中心构图' if rule == 'centerX' else '三分法'
        targets = {'thirdX': [1/3, 2/3], 'thirdY': [1/3], 'centerX': [0.5]}[rule]
        axis = int(rule == 'thirdY')
        errors = []
        for p in plans:
            if p['name'] == name:
                rect = p['rect']
                relative = (arg - rect[axis]) / (rect[axis+2] - rect[axis])
                errors.append(min(abs(relative - x) for x in targets))
        return max(errors, default=None)
    raise ValueError(rule)


def fmt(value):
    if value is None:
        return '缺失'
    if isinstance(value, float):
        return f'{value:.4f}'
    if isinstance(value, list):
        return ''.join('有' if v else '无' for v in value)
    return str(value)


checks = []
rows = []
for cid, key, label, rule, op, expected, *args in cases:
    actual = measure(data[key], rule, *args)
    passed = actual is not None and {'=': operator.eq, '>=': operator.ge, '<=': operator.le}[op](actual, expected)
    checks.append(dict(id=cid, asset=key, label=label, rule=rule, op=op, expected=expected,
                       actual=actual, passed=passed))
    status = '通过' if passed else '**失败**'
    rows.append(f"{cid} | [{key}](../../{paths[key]}) | {label} | {op} {fmt(expected)} | {fmt(actual)} | {status}")
    if not passed:
        print(cid, label, fmt(actual), op, fmt(expected), '未达标')

failed = [c['id'] for c in checks if not c['passed']]
videos = {k: len(d['frames']) for k, d in data.items() if paths[k].endswith('.webm')}
summary = f"{len(data)-len(videos)} 张照片，{len(videos)} 段视频，{sum(videos.values())} 帧。{len(checks)-len(failed)}/{len(checks)} 通过，{len(failed)} 项失败。"
print(summary)
report = ['# Aim 专项回归报告', '', summary, '', '未达标项 ' + ('、'.join(failed) or '无'), '',
          '每项单独判定。比例分母为整段采样帧数，框可用率不代表身份正确率。[测试口径](README.md)', '',
          '编号 | 素材 | 检查 | 期望 | 实测 | 结果', '---|---|---|---|---|---'] + rows
(root / 'REPORT.md').write_text('\n'.join(report)+'\n')
(root / 'results.json').write_text(json.dumps(dict(checks=checks, frames=videos, measurements=data),
                                             ensure_ascii=False, indent=2)+'\n')
sys.exit(int(bool(failed)))
