from pathlib import Path
import json, subprocess, shutil
root=Path(__file__).resolve().parents[1]
out=root/"build-demo";out.mkdir(exist_ok=True)
cases=[
 ("Different mass", [1,0],[0,0]),
 ("Equal mass, distinct mean",[1,0],[0,1]),
 ("Equal mean, different variance",[1,0,1],[0,2,0]),
 ("Equal first two moments",[2,0,0,2,0,0,0],[1,2,0,0,1,0,0]),
 ("Equal first three moments",[1,0,2,2,0,1,0],[0,3,0,0,3,0,0]),
 ("Identical histogram",[0,1,2,0],[0,1,2,0]),
]
rows=[]
for label,a,b in cases:
    code='import "lib/stats/descriptive" as d; let x = d::histogram_moment_order('+json.dumps(a)+','+json.dumps(b)+'); x.identical.to_string() + "|" + x.order.to_string()'
    raw=subprocess.check_output([str(root/"target/release/volute"),"eval",code],cwd=root,text=True).strip()
    ident,order=raw.split("|"); assert ident in ("true","false")
    delta=[sum((x-y)*j**k for j,(x,y) in enumerate(zip(a,b))) for k in range(len(a))]
    expected=next((k for k,v in enumerate(delta) if v),None)
    assert (ident=="true") == (expected is None)
    assert int(order)==(expected if expected is not None else 0)
    rows.append(dict(label=label,left=a,right=b,identical=ident=="true",order=int(order),delta=delta))
assert len(rows)==6 and {x["order"] for x in rows}==set(range(5))
(out/"native.json").write_text(json.dumps(rows),encoding="utf-8")
for name in ["index.html","style.css","app.mjs"]: shutil.copy(root/"pages-moments"/name,out/name)
print("Six actual Volute Rhai histogram moment receipts checked against independent exact integer powers.")
