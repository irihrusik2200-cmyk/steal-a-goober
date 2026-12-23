// Approximate layout of the real client GUI: lune run game/tests/dump-ui.luau && node game/tests/visual/render-ui.mjs /tmp/shots (needs playwright).
import fs from 'fs'; import { chromium } from 'playwright';
const files=fs.readdirSync('/tmp/ui').filter(f=>f.endsWith('.json'));
const child=(n,c)=>n.Children.find(x=>x.Class===c); const isGui=n=>['Frame','TextLabel','TextButton','ScrollingFrame','ViewportFrame','ImageLabel'].includes(n.Class);
const boxes=[];
function layout(n,px,py,pw,ph,S,pos,list){ // pos overrides position (layouts)
  if(n.Visible===false) return; const sc=child(n,'UIScale')?.Scale??1;
  const sz=n.sizeOverride??n.Size??[0,0,0,0]; let w=(pw*sz[0]+sz[1]*S)*sc, h=(ph*sz[2]+sz[3]*S)*sc; const S2=S*sc;
  if(n.AutomaticSize==='X') w=Math.max(w,(n.Text||'').length*n.TextSize*.5*S2);
  const a=n.AnchorPoint??[0,0]; const P=n.Position??[0,0,0,0];
  let x=pos?pos[0]:px+pw*P[0]+P[1]*S-a[0]*w, y=pos?pos[1]:py+ph*P[2]+P[3]*S-a[1]*h;
  const r={n,x,y,w,h,S:S2,kids:[]}; list.push(r); 
  const pad=child(n,'UIPadding'); let cx=x,cy=y,cw=w,ch=h; if(pad){const l=pad.PaddingLeft[1]*S2,rr=pad.PaddingRight[1]*S2,t=pad.PaddingTop[1]*S2,b=pad.PaddingBottom[1]*S2;cx+=l;cy+=t;cw-=l+rr;ch-=t+b}
  const kids=n.Children.filter(k=>isGui(k)&&k.Visible!==false).sort((p,q)=>(p.LayoutOrder??0)-(q.LayoutOrder??0));
  const L=child(n,'UIListLayout'),G=child(n,'UIGridLayout');
  if(L){const horiz=L.FillDirection==='Horizontal',gap=L.Padding[1]*S2; const m=kids.map(k=>{const s=child(k,'UIScale')?.Scale??1;return[(cw*k.Size[0]+k.Size[1]*S2)*s,(ch*k.Size[2]+k.Size[3]*S2)*s]});
    const tot=m.reduce((t,v)=>t+v[horiz?0:1],0)+gap*Math.max(0,kids.length-1); const al=(v,free)=>/Center/.test(v)?free/2:/Right|Bottom/.test(v)?free:0;
    let c=horiz?cx+al(L.HorizontalAlignment,cw-tot):cy+al(L.VerticalAlignment,ch-tot);
    kids.forEach((k,i)=>{const p=horiz?[c,cy+al(L.VerticalAlignment,ch-m[i][1])]:[cx+al(L.HorizontalAlignment,cw-m[i][0]),c];layout(k,cx,cy,cw,ch,S2,p,r.kids);c+=m[i][horiz?0:1]+gap});
  }else if(G){const gw=cw*G.CellSize[0]+G.CellSize[1]*S2,gh=ch*G.CellSize[2]+G.CellSize[3]*S2,ax=G.CellPadding[1]*S2,ay=G.CellPadding[3]*S2;const cols=Math.max(1,Math.floor((cw+ax+.5)/(gw+ax)));const used=Math.min(cols,kids.length)*(gw+ax)-ax;const ox=G.HorizontalAlignment==='Center'?(cw-used)/2:0;
    kids.forEach((k,i)=>{k.sizeOverride=[0,gw/S2,0,gh/S2];layout(k,cx,cy,cw,ch,S2,[cx+ox+(i%cols)*(gw+ax),cy+Math.floor(i/cols)*(gh+ay)],r.kids)});
  }else kids.forEach(k=>layout(k,cx,cy,cw,ch,S2,null,r.kids));
}
const rgb=c=>`rgb(${c.join(',')})`; const esc=s=>s.replace(/&/g,'&amp;').replace(/</g,'&lt;');
function html(r){const n=r.n,g=child(n,'UIGradient'),co=child(n,'UICorner'),st=n.Children.filter(c=>c.Class==='UIStroke')[0];const isText=/Text/.test(n.Class);
  let s=`position:absolute;left:${r.x}px;top:${r.y}px;width:${r.w}px;height:${r.h}px;z-index:${n.ZIndex??1};box-sizing:border-box;`;
  const bgT=n.BackgroundTransparency??0; if(bgT<1&&n.Class!=='ViewportFrame'){const c=g?g.Color:n.BackgroundColor3;s+=`background:rgba(${c.join(',')},${1-bgT});`; if(co)s+=`border-radius:${co.CornerRadius[0]?999:co.CornerRadius[1]*r.S}px;`; if(st&&!isText||st&&n.Class==='TextButton')s+=`box-shadow:0 0 0 ${st.Thickness}px ${rgb(st.Color)};`}
  if(n.Rotation)s+=`transform:rotate(${n.Rotation}deg);`; let t='';
  if(n.Class==='ViewportFrame')t=`<div style="position:absolute;inset:12%;border-radius:50%;background:#0002"></div>`;
  if(isText&&n.Text){const lim=child(n,'UITextSizeConstraint')?.MaxTextSize; const fam=/Fredoka/.test(n.FontFace||'')?'Fredoka One':'Montserrat Black';
    s+=`display:flex;overflow:hidden;font-family:'${fam}','Twemoji Mozilla';color:${rgb(n.TextColor3)};justify-content:${{Left:'flex-start',Right:'flex-end'}[n.TextXAlignment]||'center'};align-items:center;text-align:${(n.TextXAlignment||'center').toLowerCase()};line-height:1.05;white-space:${n.TextWrapped||n.TextScaled?'pre-wrap':'pre'};`;
    const size=(n.TextScaled?(lim??100):n.TextSize)*r.S; if(st)s+=`-webkit-text-stroke:${st.Thickness*1.6}px ${rgb(st.Color)};paint-order:stroke fill;`;
    t=`<span class="${n.TextScaled?'fit':'txt'}" data-max="${size}" data-min="${lim?8*r.S:4}" data-path="${esc(n.Name+': '+n.Text)}" style="font-size:${size}px">${esc(n.Text)}</span>`}
  const kids=r.kids.map(html).join(''); return `<div style="${s}isolation:isolate">${t}</div>`.replace('</div>',()=>'')+ (t?'':'')+`<div style="position:absolute;left:${-r.x}px;top:${-r.y}px;">${''}</div>`+wrap(kids,r)+'</div>'}
const wrap=(k,r)=>k?`<div style="position:absolute;left:${-r.x}px;top:${-r.y}px;width:0;height:0;${r.n.Class==='ScrollingFrame'?'':''}">${k}</div>`:'';
const flat=(rs,o=[])=>{for(const r of rs){o.push(r);flat(r.kids,o)}return o}; const hit=(a,b)=>Math.min(a.x+a.w,b.x+b.w)-Math.max(a.x,b.x)>1&&Math.min(a.y+a.h,b.y+b.h)-Math.max(a.y,b.y)>1;
const b=await chromium.launch(); let problems=0; fs.mkdirSync(process.argv[2],{recursive:true});
for(const f of files){const d=JSON.parse(fs.readFileSync('/tmp/ui/'+f),(k,v)=>k==='Children'&&!Array.isArray(v)?[]:v); const rs=[]; d.tree.Children.filter(isGui).forEach(k=>layout(k,0,0,d.width,d.height,1,null,rs)); const all=flat(rs); const out=[];
  const W=d.width,H=d.height,small=Math.min(W,H)<=500; const ctl=d.touch?[small?{name:'JUMP',x:W-95,y:H-90,w:70,h:70}:{name:'JUMP',x:W-170,y:H-210,w:120,h:120},{name:'STICK',x:0,y:H*(small?.62:.72),w:W*.3,h:H}]:[]; const topbar={name:'ROBLOX ICONS',x:0,y:0,w:d.touch?150:200,h:56};
  if(d.window==='HUD'){const top=rs.filter(r=>['TopBar','LeftPanel','RightPanel','QuickActions','BottomNav'].includes(r.n.Name)).flatMap(r=>r.kids.map(k=>({...k,name:r.n.Name+'/'+k.n.Name})));
    for(const [i,p] of top.entries()){for(const q of [...top.slice(i+1),...ctl,topbar])if(hit(p,q)&&p.name.split('/')[0]!==(q.name||'').split('/')[0])out.push(`${p.name} overlaps ${q.name}`); if(p.x<-1||p.y<-1||p.x+p.w>W+1||p.y+p.h>H+1)out.push(`${p.name} leaves the screen (${[p.x,p.y,p.x+p.w,p.y+p.h].map(Math.round)})`)}
    const area=top.reduce((t,p)=>t+p.w*p.h,0)/(W*H); out.push(`info: HUD covers ${(area*100).toFixed(0)}% of the screen`)}
  else{const win=rs.find(r=>r.n.Name==='Windows').kids.find(r=>r.n.Name===d.window); if(!win)out.push('window not visible'); else if(win.x<0||win.y<0||win.x+win.w>W||win.y+win.h>H)out.push(`window leaves the screen ${[win.x,win.y,win.x+win.w,win.y+win.h].map(Math.round)}`)}
  if(d.touch)for(const r of all)if(r.n.Class==='TextButton'&&!['Dim'].includes(r.n.Name)&&(d.window==='HUD'||win(r,rs,d.window))&&Math.min(r.w,r.h)<30)out.push(`small button ${r.n.Name} ${Math.round(r.w)}x${Math.round(r.h)}`);
  const pg=await b.newPage({viewport:{width:W,height:H},deviceScaleFactor:d.width<900?2:1}); const ghost=d.window==='HUD'?[...ctl,topbar].map(c=>`<div style="position:absolute;left:${c.x}px;top:${c.y}px;width:${c.w}px;height:${Math.min(c.h,H-c.y)}px;border:2px dashed #fff8;border-radius:14px;color:#fff;font:10px sans-serif">${c.name}</div>`).join(''):'';
  await pg.setContent(`<body style="margin:0;overflow:hidden;background:linear-gradient(#8fd2ff,#9ce07c)"><div id=root style="position:absolute;left:0;top:0">${rs.sort((p,q)=>(p.n.ZIndex??1)-(q.n.ZIndex??1)).map(html).join('')}</div>${ghost}</body>`); await pg.evaluate(()=>document.fonts.ready);
  const tiny=await pg.evaluate(()=>{const bad=[];for(const e of document.querySelectorAll('.fit')){let s=+e.dataset.max;const p=e.parentElement;const ok=()=>e.offsetWidth<=p.clientWidth+1&&e.offsetHeight<=p.clientHeight+1;while(s>+e.dataset.min&&!ok()){s*=.95;e.style.fontSize=s+'px'}if(p.offsetParent!==null&&s<8.5)bad.push([e.dataset.path.slice(0,44),+s.toFixed(1),ok()])}for(const e of document.querySelectorAll('.txt')){if(e.offsetWidth>e.parentElement.clientWidth+2)bad.push([e.dataset.path.slice(0,44)+' (cut off)',+parseFloat(e.style.fontSize).toFixed(1),false])}return bad});
  await pg.screenshot({path:`${process.argv[2]}/${f.replace('.json','.png')}`}); await pg.close();
  const t=tiny; const real=out.filter(o=>!o.startsWith('info')); problems+=real.length; console.log(f.replace('.json',''),'|',[...new Set(out)].join('; ')||'ok',t.length?`| small text (${t.length}): `+t.slice(0,7).map(x=>x.join(' ')).join(' ; '):'');}
function win(r,rs,name){const w=rs.find(q=>q.n.Name==='Windows').kids.find(q=>q.n.Name===name);return w&&flat([w]).includes(r)}
await b.close(); console.log('problems',problems);
