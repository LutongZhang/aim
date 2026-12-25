from pathlib import Path
import json,sys,subprocess,hashlib
out=Path(sys.argv[1])
assets=Path('TestAssets')
jobs={}
manifest=json.loads(Path('Tests/Special/assets.json').read_text())
for path, expected in manifest.items():
    if hashlib.sha256(Path(path).read_bytes()).hexdigest()!=expected:
        raise ValueError("素材校验失败 "+path)
for base in ['Commons','Special']:
    for f in sorted((assets/base).iterdir()):
        if str(f) not in manifest:continue
        name=f.stem
        video=f.suffix=='.webm'
        kind='image'
        points=[]
        if video:
            if name in ['kitten','cat-play','kitten-wide']:kind='cat'
            elif name in ['dogs','running']:kind='dog'
            elif name in ['street','2-3']:kind='person'
            else:kind='motion'
            seq=out/name
            seq.mkdir(exist_ok=True)
            subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(f),'-t','8','-vf','fps=4,scale=640:640:force_original_aspect_ratio=decrease','-q:v','2',str(seq/'%04d.jpg')],check=True)
            expected_frames=27 if name=='1-10' else 32
            if len(list(seq.glob('*.jpg'))) != expected_frames:
                raise ValueError('抽帧数异常 '+name)
            path=str(seq)
        else:
            path=str(f)
            if name in ['plant','window','close']:
                kind='object'
                points=[dict(plant=[0.54,0.47],window=[0.44,0.46],close=[0.52,0.49])[name]]
            if name in ['road','road-wide','7-1','7-5','7-6','7-8','perspective']:
                kind='line'
                points=[{'road':[0.5,0.55],'road-wide':[0.52,0.49],'7-1':[0.54,0.67]}.get(name,[0.5,0.5])]
        assert name not in jobs
        jobs[name]=dict(path=path,video=video,kind=kind,points=points)
(out/'inputs.json').write_text(json.dumps(jobs,indent=2))
