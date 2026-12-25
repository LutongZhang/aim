"""Executable examples for Aim's provider-independent photography API."""
import json
import unittest
from pathlib import Path

from jsonschema import Draft202012Validator, ValidationError


def load(name):
    return json.loads((Path(__file__).parent / (name + '.json')).read_text())


def validate(kind, data):
    schema = load(kind + '.schema')
    Draft202012Validator.check_schema(schema)
    Draft202012Validator(schema).validate(data)


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def bounds(rect):
    for pos, size in [('x', 'width'), ('y', 'height')]:
        require(rect[pos] + rect[size] <= 1.000001, 'box outside frame')


def check(request, response, guide=None):
    validate('request', request)
    validate('response', response)
    for item in [response] + ([guide] if guide else []):
        require(all(item[k] == request[k] for k in ('requestId', 'frameId')), 'stale frame')
    plans = {p['id']: p for p in response['plans']}
    require(len(plans) == len(response['plans']) <= request['maxPlans'], 'plan count or duplicate')
    zooms = (request['context'] or {}).get('availableZooms', [])
    for plan in plans.values():
        preview, geo = plan['preview'], plan['geometry']
        move = plan['movement']
        if move and move['estimatedDistanceCm'] is not None:
            require((request['context'] or {}).get('subjectDistanceCm') is not None, 'no metric reference')
        require(plan['visual']['anchors'][0]['required'], 'primary must be required')
        require(max(preview['x'], preview['y']) + preview['size'] <= 1.000001, 'crop overflow')
        if move or geo['pitch'] is not None or (geo['roll'] and geo['roll']['targetDeg'] != 0):
            require(preview['type'] == 'reference', 'viewpoint change')
        require(not zooms or geo['preferredZoom'] is None or geo['preferredZoom'] in zooms, 'unsupported zoom')
        anchors = {a['id']: a for a in plan['visual']['anchors']}
        require(len(anchors) == len(plan['visual']['anchors']), 'duplicate anchor')
        for a in anchors.values():
            bounds(a['sourceBox'])
            t = a['target']
            if t['height'] is not None:
                require(t['height']/2 <= min(t['cy'], 1-t['cy']) + 1e-6, 'clipped target')
        for rel in plan['visual']['relations']:
            ids = {rel['a'], rel['b']}
            require(len(ids) == 2 and ids <= anchors.keys(), 'bad relation')
            require(all(anchors[i]['required'] for i in ids), 'optional relation endpoint')
    if guide is not None:
        validate('guidance', guide)
        require(guide['planId'] in plans, 'unknown plan')
        require(guide['provider'] == response['provider'], 'wrong provider')
        selected = plans[guide['planId']]
        ids = {a['id'] for a in selected['visual']['anchors']}
        matches = {m['anchorId']: m for m in guide['matches']}
        require(len(matches) == len(guide['matches']) and matches.keys() <= ids, 'anchor ids')
        for m in matches.values():
            bounds(m['targetBox'])
            if 'currentBox' in m:
                bounds(m['currentBox'])
            else:
                require(not m['aligned'], 'untracked match')
        if guide['state'] == 'ready':
            for a in selected['visual']['anchors']:
                if a['required']:
                    require(matches.get(a['id'], {}).get('aligned'), 'missing required match')
        if 'suggestion' in guide:
            hint = guide['suggestion']
            allowed = dict(translate=['lower','raise','left','right','closer','farther'], pan=['left','right'], tilt=['up','down'], roll=['clockwise','counterclockwise'],
                           scale=['closer','farther'], subject=['left','right'])
            require(hint['direction'] in allowed[hint['action']], 'wrong direction')


class Contract(unittest.TestCase):
    def setUp(self):
        self.req = load('examples/request')
        self.res = load('examples/openai')
        self.plan = self.res['plans'][0]
        self.guide = load('examples/guidance')

    def test_both_providers(self):
        check(self.req, load('examples/local'))
        check(self.req, self.res, self.guide)

    def test_image_without_sensors(self):
        self.req['context'] = None
        check(self.req, load('examples/local'))

    def test_ready_without_moving(self):
        # Advice can still be present when the visual goal already holds.
        ready = load('examples/ready')
        check(self.req, self.res, ready)
        for key in ready['checks']:
            for value in ['unknown', 'fail']:
                ready['checks'][key] = value
                with self.assertRaises(ValidationError):
                    check(self.req, self.res, ready)
            ready['checks'][key] = 'pass'
        ready['stableMs'] = 599
        with self.assertRaises(ValidationError):
            check(self.req, self.res, ready)

    def test_metric_hint(self):
        self.req['context']['subjectDistanceCm'] = 350
        self.plan['movement']['estimatedDistanceCm'] = 20
        check(self.req, self.res, self.guide)
        check(self.req, self.res, load('examples/ready'))

    def test_legacy_rejected(self):
        self.plan['camera'] = {'height':'waist'}
        with self.assertRaises(ValidationError):
            check(self.req, self.res)

    def test_empty(self):
        self.res['plans'] = []
        check(self.req, self.res)

    def test_invalid_changes(self):
        for item, field, bad in [
            (self.res, 'frameId', 'old'), (self.plan['preview'], 'x', .7),
            (self.plan['geometry']['pitch'], 'targetDeg', 92),
            (self.plan['geometry'], 'preferredZoom', 9),
            (self.plan['movement'], 'estimatedDistanceCm', 30),
            (self.plan['movement'], 'direction', 'waist'),
            (self.guide, 'provider', 'local'),
            (self.plan['preview'], 'type', 'crop'), (self.plan['visual']['anchors'][0], 'id', 'm'),
            (self.plan['visual']['relations'][0], 'b', 'missing'),
            (self.plan['visual']['anchors'][0]['sourceBox'], 'height', .99),
            (self.guide, 'planId', 'old'), (self.guide, 'state', 'ready'),
            (self.guide['suggestion'], 'direction', 'left'),
            (self.guide['suggestion'], 'required', True)]:
            with self.subTest(field=field, bad=bad):
                old = item[field]
                item[field] = bad
                with self.assertRaises((ValidationError, ValueError)):
                    check(self.req, self.res, self.guide)
                item[field] = old


if __name__ == '__main__':
    unittest.main()
