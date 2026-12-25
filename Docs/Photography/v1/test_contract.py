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
        preview, cam = plan['preview'], plan['camera']
        require(max(preview['x'], preview['y']) + preview['size'] <= 1.000001, 'crop overflow')
        if cam['height'] != 'keep' or cam['pitchDeg'] is not None:
            require(preview['type'] == 'reference', 'viewpoint change')
        require(not zooms or cam['zoom'] is None or cam['zoom'] in zooms, 'unsupported zoom')
        anchors = {a['id']: a for a in plan['anchors']}
        require(len(anchors) == len(plan['anchors']), 'duplicate anchor')
        for a in anchors.values():
            bounds(a['sourceBox'])
            t = a['target']
            if t['height'] is not None:
                require(t['height']/2 <= min(t['cy'], 1-t['cy']) + 1e-6, 'clipped target')
        for rel in plan['relations']:
            ids = {rel['a'], rel['b']}
            require(len(ids) == 2 and ids <= anchors.keys(), 'bad relation')
            require(all(anchors[i]['required'] for i in ids), 'optional relation endpoint')
    if guide is not None:
        validate('guidance', guide)
        require(guide['planId'] in plans, 'unknown plan')
        selected = plans[guide['planId']]
        require(guide['anchorId'] is None or any(a['id'] == guide['anchorId']
                for a in selected['anchors']), 'unknown anchor')
        for key in ('currentBox', 'targetBox'):
            if guide[key] is not None:
                bounds(guide[key])
        require((guide['state'] == 'ready') == (guide['action'] == 'capture'), 'false ready')
        if guide['action'] == 'tilt':
            require(guide['direction'] in ('up', 'down') and
                    guide['angleRemainingDeg'] is not None, 'tilt cue')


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

    def test_empty(self):
        self.res['plans'] = []
        check(self.req, self.res)

    def test_invalid_changes(self):
        for item, field, bad in [
            (self.res, 'frameId', 'old'), (self.plan['preview'], 'x', .7),
            (self.plan['camera'], 'pitchDeg', 92), (self.plan['camera'], 'zoom', 9),
            (self.plan['preview'], 'type', 'crop'), (self.plan['anchors'][0], 'id', 'm'),
            (self.plan['relations'][0], 'b', 'missing'),
            (self.plan['anchors'][0]['sourceBox'], 'height', .99),
            (self.guide, 'planId', 'old'), (self.guide, 'state', 'ready'),
            (self.guide, 'direction', 'left')]:
            with self.subTest(field=field, bad=bad):
                old = item[field]
                item[field] = bad
                with self.assertRaises((ValidationError, ValueError)):
                    check(self.req, self.res, self.guide)
                item[field] = old


if __name__ == '__main__':
    unittest.main()
