"""Complement the count checks with additional spatial and species checks."""
import json
from pathlib import Path

samples = json.loads(Path(__file__).with_name('results.json').read_text())['measurements']
failures = []


def check(name, passed):
    print('PASS' if passed else 'FAIL', name)
    if not passed:
        failures.append(name)


# The lone hiker is left of the valley. A false positive on a rock should not pass.
boxes = samples['0-10']['frames'][0]['person']
check('远景人形框覆盖徒步者', any(l < .17 < r and t < .53 < b and r-l < .10 for l,t,r,b in boxes))

# Either road edge can be selected, but its near endpoint must be below the
# horizon and its far endpoint must move closer to the annotated vanishing point.
for key,x,y in [('road',.50,.55),('road-wide',.52,.49)]:
    lines = samples[key]['frames'][0]['lines']
    check(key+' 引导线朝向道路消失点', any(
        near_y > far_y > y and abs(near_x-x) > abs(far_x-x)
        and abs(far_x-x) < .2 and far_y-y < .2 and abs(near_x-x) > .2
        for near_x,near_y,far_x,far_y in lines))

for key in ['dogs','running']:
    frames = samples[key]['frames']
    check(key+' 犬只未被误判为猫', not any(f['cat'] for f in frames))

for key in ['7-5','7-6','7-8','road','road-wide']:
    frame = samples[key]['frames'][0]
    check(key+' 空景无人物或宠物误报', not (frame['person'] or frame['cat'] or frame['dog']))

if failures:
    raise SystemExit(1)
