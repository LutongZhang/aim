import unittest, json, os, base64
from unittest.mock import patch
import server

class Check(unittest.TestCase):
    def test_contracts(self):
        images=[base64.b64encode(b'\xff\xd8\xffmock').decode()]*3
        text='{"order":[2,1,3]}'
        cases={
            'openai': {'output':[{'type':'message','content':[{'type':'output_text','text':text}]}]},
            'anthropic': {'content':[{'type':'text','text':text}]},
            'google': {'candidates':[{'content':{'parts':[{'text':text}]}}]},
            'qwen': {'choices':[{'message':{'content':text}}]}}
        for k,fixture in cases.items():
            model,key=server.MODELS[k]
            for mode in ['placement','composition']:
                with self.subTest(k=k,mode=mode),patch.dict(os.environ,{key:'mock-token'}),patch('server.urllib.request.build_opener') as op:
                    op.return_value.open.return_value.__enter__.return_value.read.return_value=json.dumps(fixture)
                    self.assertEqual(server.rank(dict(images=images,provider=k,mode=mode)),dict(model=model,order=[2,1,3]))
                    req=op.return_value.open.call_args.args[0]
                    self.assertTrue(req.full_url.startswith("https://"))
                    self.assertEqual(req.data.decode().count(images[0]),3)
                    self.assertNotIn("mock-token",req.data.decode())
                    self.assertIn(model,req.full_url+req.data.decode())
    def test_bad_orders(self):
        for order in [[1,1],[1,3],[1],[True,2],[2,1,3]]:
            obj={'choices':[{'message':{'content':json.dumps(dict(order=order))}}]}
            with self.assertRaises(ValueError): server.parse('qwen',obj,2)
    def test_bad_images(self):
        for images in [[],['fake'],['abc','def'],['a']*7]:
            with self.assertRaises(ValueError): server.rank(dict(images=images,provider='openai',mode='composition'))
    def test_direct(self):
        token=base64.b64encode(b'\xff\xd8\xffmock').decode()
        one=dict(title="人景呼应",x=.04,y=.15,size=.8)
        two=dict(title="山峰",x=.45,y=.1,size=.5)
        rows=[one,one,dict(one,x=.05),dict(one,size=0),dict(one,x=-.1),dict(one,y=.9),two]
        answer=json.dumps(dict(crops=rows))
        cases={
            'openai': {'output':[{'type':'message','content':[{'type':'output_text','text':answer}]}]},
            'anthropic': {'content':[{'type':'text','text':answer}]},
            'google': {'candidates':[{'content':{'parts':[{'text':answer}]}}]},
            'qwen': {'choices':[{'message':{'content':answer}}]}}
        for k,fixture in cases.items():
            model,key=server.MODELS[k]
            with self.subTest(k=k),patch.dict(os.environ,{key:'secret'}),patch('server.urllib.request.build_opener') as op:
                op.return_value.open.return_value.__enter__.return_value.read.return_value=json.dumps(fixture)
                got=server.rank(dict(images=[token],provider=k,mode="compose"))
                self.assertEqual(got,dict(model=model,crops=[one,two]))
                body=op.return_value.open.call_args.args[0].data.decode()
                self.assertEqual(body.count(token),1)
                self.assertIn("single complete",body)
                self.assertNotIn("Compare 1 images",body)
        with self.assertRaises(ValueError): server.rank(dict(images=[token]*2,provider="openai",mode="compose"))
        for invalid in [dict(one,size=True),dict(one,x=float('nan')),dict(one,title=''),dict(one,y=2)]:
            with self.assertRaises(ValueError): server.validate_crops(dict(crops=[invalid]))
    def test_known_failures(self):
        import io,urllib.error
        for code,category in [('insufficient_quota','quota'),('rate_limit_exceeded','rate'),('model_not_found','model'),('invalid_image','image'),('unexpected','provider')]:
            raw=json.dumps(dict(error=dict(code=code,message='private content'))).encode()
            error=urllib.error.HTTPError("https://example.org",429,"",{},io.BytesIO(raw))
            self.assertEqual(server.upstream_failure(error),dict(upstream=429,error=category))
        with self.assertRaisesRegex(ValueError,'refusal'):
            server.parse('openai',{'output':[{'content':[{'type':'refusal'}]}]},1,'compose')
    def test_probe(self):
        import io
        obj=object.__new__(server.Handler)
        obj.path='/rank'
        body=b'{"provider":"openai","mode":"probe"}'
        obj.rfile=io.BytesIO(body)
        obj.headers={'Authorization':'Bearer TEST','Content-Length':str(len(body))}
        obj.connection=unittest.mock.Mock()
        obj.reply=unittest.mock.Mock()
        model=server.MODELS['openai'][0]
        with patch.dict(os.environ,{'AIM_TOKEN':'TEST','OPENAI_API_KEY':'mock'}),patch('server.urllib.request.build_opener') as op:
            op.return_value.open.return_value.__enter__.return_value.read.return_value=json.dumps({'id':model})
            obj.do_POST()
            obj.reply.assert_called_once_with(200,dict(model=model,ok=True))
            req=op.return_value.open.call_args.args[0]
            self.assertEqual(req.get_method(),'GET')
            self.assertIsNone(req.data)
            self.assertEqual(req.full_url,'https://api.openai.com/v1/models/'+model)
            obj.headers['Authorization']='Bearer WRONG'
            obj.do_POST()
            obj.reply.assert_called_with(401,{})
            self.assertEqual(op.call_count,1)
if __name__=='__main__': unittest.main()
