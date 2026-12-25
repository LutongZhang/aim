import ssl, unittest, tempfile, hashlib
from pathlib import Path
from mac import identity

class Pair(unittest.TestCase):
    def test_cert(self):
        with tempfile.TemporaryDirectory() as d:
            ctx,pin=identity(Path(d),"192.168.1.2")
            pem=(Path(d)/"server.pem").read_text()
            client=ssl.create_default_context(cadata=pem)
            a,b,c,e=[ssl.MemoryBIO() for _ in range(4)]
            left=client.wrap_bio(a,b,server_hostname="192.168.1.2")
            right=ctx.wrap_bio(c,e,server_side=True)
            for _ in range(8):
                for sock,source,dest in [(left,b,c),(right,e,a)]:
                    try: sock.do_handshake()
                    except ssl.SSLWantReadError: pass
                    dest.write(source.read())
            self.assertEqual(hashlib.sha256(left.getpeercert(True)).hexdigest(),pin)
if __name__=="__main__": unittest.main()
