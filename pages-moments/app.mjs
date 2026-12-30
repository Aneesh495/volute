const $=id=>document.getElementById(id);let data=[];
function independent(a,b){return a.map((_,k)=>a.reduce((total,v,j)=>total+(v-b[j])*j**k,0))}
function render(){const r=data[Number($("case").value)];if(!r)return;
 const chart=$("chart");chart.replaceChildren();const max=Math.max(1,...r.left,...r.right);
 for(let i=0;i<r.left.length;i++){const group=document.createElement("div");group.className="bucket";const bars=document.createElement("div");bars.className="bars";
 for(const [name,v] of [["left",r.left[i]],["right",r.right[i]]]){const b=document.createElement("div");b.className="bar "+name;b.style.height=Math.max(10,v/max*100)+"%";b.textContent=v;b.setAttribute("aria-label",name+" count "+v);bars.append(b)}const label=document.createElement("span");label.textContent=i;group.append(bars,label);chart.append(group)}
 $("verdict").textContent=r.identical?"Identical histograms":"First difference: k = "+r.order;
 $("explanation").textContent=r.identical?"All counts agree exactly.":"Every lower moment agrees; the first differing raw sum has difference "+r.delta[r.order]+".";
 const body=$("moments");body.replaceChildren();for(const [i,v] of r.delta.entries()){const tr=document.createElement("tr");tr.dataset.different=String(v!==0);for(const value of [i,v,v===0?"Yes":"No"]){const td=document.createElement("td");td.textContent=value;tr.append(td)}body.append(tr)}
}
try{let res=await fetch("./native.json");if(!res.ok)throw Error("native receipts unavailable");data=await res.json();if(data.length!==6)throw Error("unexpected receipt count");for(const r of data){const delta=independent(r.left,r.right),first=delta.findIndex(v=>v!==0);if(JSON.stringify(delta)!==JSON.stringify(r.delta)||r.identical!==(first===-1)||r.order!==(first===-1?0:first))throw Error("native/oracle mismatch");const opt=document.createElement("option");opt.value=$("case").length;opt.textContent=r.label;$("case").append(opt)}$("status").textContent="6 native receipts · independent exact integer checks matched";$("case").value="3";render()}catch(e){data=[];$("status").textContent="Unable to verify: "+e.message;$("case").disabled=true;$("reset").disabled=true}
$("case").addEventListener("change",render);$("reset").addEventListener("click",()=>{$("case").value="3";render()});
