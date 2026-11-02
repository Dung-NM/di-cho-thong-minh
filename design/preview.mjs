// Dựng bản xem thử tại máy từ Main.dc.html: một trình dựng nhỏ hiểu sc-if, sc-for, {{ }}
import fs from 'fs';
const [, , mainFile, presetFile, outFile] = process.argv;
const src = fs.readFileSync(mainFile, 'utf8');
const tpl = src.match(/<\/helmet>([\s\S]*?)<\/x-dc>/)[1];
const js = src.match(/data-dc-script[^>]*>([\s\S]*?)<\/script>/)[1];
fs.writeFileSync(outFile, `<!doctype html><html lang="vi"><head><meta charset="utf-8">${src.match(/<link rel="stylesheet"[^>]*>/)[0]}<style>body{margin:0;background:#888}#g{display:flex;gap:20px;padding:20px;flex-wrap:wrap}.c>b{display:block;font:14px sans-serif;color:#fff}pre{background:#fff;margin:0}</style></head><body><div id="g"></div><pre id="log"></pre><template id="t">${tpl}</template><script>
class DCLogic{constructor(p){this.props=p||{}}setState(o){const n=typeof o==='function'?o(this.state):o;this.state={...this.state,...n};this._r&&this._r()}}
${js}
const LOG=[];const log=(m)=>{LOG.push(m);document.getElementById('log').textContent=LOG.join('\\n')};
const get=(p,s)=>{p=p.trim();if(p==='true')return true;if(p==='false')return false;let v=s;for(const k of p.split('.')){if(v==null){miss.add(p);return undefined}v=v[k]}if(v===undefined)miss.add(p);return v};
const miss=new Set();const NS='http://www.w3.org/2000/svg';
function draw(n,s,out){if(n.nodeType===3){const t=n.nodeValue.replace(/\\{\\{(.*?)\\}\\}/g,(_,p)=>{const v=get(p,s);return v==null?'':v});out.append(t);return}if(n.nodeType!==1)return;const tag=n.localName;
if(tag==='sc-if'){const m=n.getAttribute('value').match(/\\{\\{(.*?)\\}\\}/)[1];if(get(m,s))n.childNodes.forEach(c=>draw(c,s,out));return}
if(tag==='sc-for'){const m=n.getAttribute('list').match(/\\{\\{(.*?)\\}\\}/)[1];(get(m,s)||[]).forEach((it,i)=>{const q=Object.create(s);q[n.getAttribute('as')]=it;q.$index=i;n.childNodes.forEach(c=>draw(c,q,out))});return}
const e=n.namespaceURI===NS?document.createElementNS(NS,tag):document.createElement(tag);
for(const a of n.attributes){const w=a.value.match(/^\\{\\{([^}]*)\\}\\}$/);if(a.name.startsWith('on')){const f=get(w[1],s);if(typeof f!=='function')log('KHONG CO HAM '+w[1]);else e.addEventListener(a.name==='onchange'?'input':'click',f);continue}
let v=w?get(w[1],s):a.value.replace(/\\{\\{(.*?)\\}\\}/g,(_,p)=>get(p,s)??'');if(a.name==='value'){e.value=v;if(tag==='textarea')e.textContent=v;continue}if(a.name==='disabled'){e.disabled=!!v;continue}if(v==null)continue;e.setAttribute(a.name,v)}
n.childNodes.forEach(c=>draw(c,s,e));out.append(e)}
const T=document.getElementById('t').content;
function mount(start,box){const c=new Component({start});c._r=()=>{box.replaceChildren();const v=c.renderVals();T.childNodes.forEach(n=>draw(n,v,box))};c._r();return c}
function audit(name,box){const root=box.querySelector('div');const R=root.getBoundingClientRect();
for(const e of root.querySelectorAll('*')){if(e.closest('svg'))continue;const r=e.getBoundingClientRect();if(!r.width)continue;const cs=getComputedStyle(e);
if(e.scrollWidth>e.clientWidth+1&&cs.overflowX==='visible'&&cs.display!=='inline'&&e.clientWidth)log(name+' TRAN NGANG '+e.localName+' '+e.textContent.trim().slice(0,40)+' '+e.scrollWidth+'>'+e.clientWidth);
if(e.localName==='button'&&(r.height<43.5||r.width<43.5)&&e.getAttribute('aria-label')!=='Đóng')log(name+' NUT NHO '+Math.round(r.width)+'x'+Math.round(r.height)+' '+(e.textContent.trim()||e.getAttribute('aria-label')));
let sc=e.parentElement,inX=false;while(sc&&sc!==root){if(getComputedStyle(sc).overflowX==='auto'&&sc.scrollWidth>sc.clientWidth+1&&getComputedStyle(sc).flexWrap==='nowrap'&&getComputedStyle(sc).flexDirection==='row')inX=true;sc=sc.parentElement}
if(!inX&&(r.right>R.right+1||r.left<R.left-1))log(name+' RA NGOAI '+e.localName+' '+e.textContent.trim().slice(0,30))}}
const PRE=${fs.readFileSync(presetFile, 'utf8')};const only=new URLSearchParams(location.search).get('n');
window.APP={mount,log,miss,PRE,audit};
if(!location.hash.includes('test')){const [a,b]=(only||'0-99').split('-').map(Number);PRE.slice(a,b).forEach(([f,p])=>{const w=document.createElement('div');w.className='c';w.innerHTML='<b>'+f+'</b><div></div>';document.getElementById('g').append(w);mount(p,w.lastChild)});document.fonts.ready.then(()=>{document.querySelectorAll('.c').forEach(w=>audit(w.firstChild.textContent,w.lastChild));if(miss.size)log('THIEU '+[...miss].join(', '));log('CHU '+[...document.fonts].filter(f=>f.status==='loaded').map(f=>f.family).filter((x,i,a)=>a.indexOf(x)===i).join(', '));log('XONG')})}
</script>__EXTRA__</body></html>`.replace('__EXTRA__', process.argv[5] ? `<script>${fs.readFileSync(process.argv[5], 'utf8')}</script>` : ''));
