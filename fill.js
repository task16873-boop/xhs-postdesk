// Only exact topic candidates may be selected. Never submit.
const onPage=()=>location.origin==="https://creator.xiaohongshu.com" && /^\/publish\/publish\/?$/.test(location.pathname);
if(!onPage()) return '请先登录小红书创作服务平台并进入上传图文页。';
const visible=n=>n.getClientRects().length && getComputedStyle(n).visibility!=='hidden';
const find=s=>Array.from(document.querySelectorAll(s)).filter(visible);
const fields=()=>[find('input[placeholder*="标题"],textarea[placeholder*="标题"]'),find('.tiptap[contenteditable="true"],.ql-editor[contenteditable="true"],[contenteditable="true"][role="textbox"],textarea[placeholder*="正文"],textarea[placeholder*="描述"]')];
const read=n=>(n.value??n.innerText??'').trim();
const same=(a,b)=>a.replace(/\s+/gu,'')===b.replace(/\s+/gu,'');
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
let [t,b]=fields();
if(!retry&&!topicsOnly){
 const candidates=[...document.querySelectorAll('input[type=file]')].filter(n=>n.multiple && !n.disabled && /image|png|jpe?g/i.test(n.accept) && !/video/i.test(n.accept));
 if(candidates.length!==1)return '请选择「上传图文」的空白页面，或拖动左侧图片组。未上传。';
 const target=candidates[0];
 if(target.files.length || find('.img-preview-area img,.upload-img-item,.image-preview-item,.img-container img').length || [...t,...b].some(n=>read(n)))return '已有内容，未覆盖。请检查草稿或使用「只补文字」。';
 if(!pics.length)return '图片未就绪。';
 const dt=new DataTransfer();
 for(const pic of pics){
 const bytes=Uint8Array.from(atob(pic.data),c=>c.charCodeAt(0));
 dt.items.add(new File([bytes],pic.name,{type:'image/png'}));
 }
 if(!onPage()||!target.isConnected)return '页面变化，已停止。';
 target.files=dt.files;
 target.dispatchEvent(new Event('change',{bubbles:true}));
}
if(topicsOnly&&b.length!==1)return "请先打开需要识别话题的图文草稿。";
for(let k=0;!topicsOnly&&k<60;k++){
 if(!onPage())return '页面变化，已停止。';
 [t,b]=fields();
 if(t.length===1 && b.length===1)break;
 await sleep(350);
}
if(!topicsOnly&&(t.length!==1||b.length!==1))return '没有识别到唯一的标题、正文框。请检查图片并点「只补文字」。';
const ed=b[0];
async function topics(){
 let edNow=ed;
 const norm=s=>s.replace(/[\u200b-\u200d\ufeff]/g,'').trim();
 const marked='.tiptap-topic,a[data-topic],[data-type="topic"],[data-topic-id],a[href*="/topic/"]';
 const tagText=n=>{
   // XHS stores a hidden [话题]# suffix inside the selected topic.
   // Only ignore this metadata inside a recognized topic, never in the draft.
   let label=n;
   if(n.matches(marked)&&n.querySelector('.content-hide')){
     label=n.cloneNode(true);
     label.querySelectorAll('span.content-hide').forEach(el=>{
       if(norm(el.textContent)==='[话题]#')el.remove();
     });
   }
   return '#'+norm(label.textContent).replace(/^#/,'');
 };
 // Rebuild offsets after every selection. The site can replace whole paragraphs.
 function scan(){
   const boxes=fields()[1];
   if(!onPage()||boxes.length!==1||!boxes[0].isContentEditable)return null;
   edNow=boxes[0];
   let text='';
   const spans=[];
   function visit(n){
     if(n.nodeType===3){
       spans.push({start:text.length,node:n});
       text+=n.data;return;
     }
     if(n.nodeType!==1)return;
     if(n.matches(marked)){
       text+=' ';spans.push({start:text.length,blue:true});
       text+=tagText(n)+' ';return;
     }
     if(n.matches('p,div,li,br'))text+='\n';
     n.childNodes.forEach(visit);
     if(n.matches('p,div,li'))text+='\n';
   }
   visit(edNow);
   const tags=[];
   let end=text.length;
   for(const m of [...text.matchAll(/#[\p{L}\p{M}\p{N}_-]+/gu)].reverse()){
     if(norm(text.slice(m.index+m[0].length,end)))break;
     const s=spans.findLast(x=>x.start<=m.index);
     if(!s||s.node?.parentElement.closest('[contenteditable=false]'))break;
     tags.unshift({name:m[0],blue:!!s.blue,pos:m.index});
     end=m.index;
   }
   function range(i){
     const t=tags[i],last=t.pos+t.name.length;
     const a=spans.findLast(x=>x.start<=t.pos),b=spans.findLast(x=>x.start<last);
     if(!a?.node||!b?.node||last-b.start>b.node.length)return null;
     const r=document.createRange();
     r.setStart(a.node,t.pos-a.start);r.setEnd(b.node,last-b.start);
     return r.toString()===t.name?r:null;
   }
   return {tags,range,key:norm(text).replace(/\s/g,'')};
 }
 const initial=scan();
 if(!initial)return '请在官网正文框内逐个选择话题。';
 const names=initial.tags.map(t=>t.name);
 if(!names.length)return '没有找到文末 #话题。';
 let cached=initial;
 const edits=new MutationObserver(()=>{cached=null});
 const observe=()=>edits.observe(edNow,{childList:true,subtree:true,characterData:true,attributes:true,attributeFilter:['data-topic','data-topic-id','class','contenteditable']});
 observe();
 const matchesDraft=s=>s&&s.key===initial.key&&s.tags.length===names.length&&s.tags.every((t,i)=>t.name===names[i]);
 const current=()=>{
   if(!onPage())return null;
   if(!cached||edits.takeRecords().length||!edNow.isConnected||!edNow.isContentEditable){
     edits.disconnect();
     cached=scan();
     if(cached)observe();
   }
   return matchesDraft(cached)?cached:null;
 };
 function choice(tag){
  const rows=Array.from(document.querySelectorAll('div.item,[role=option],.topic-item,.topic-suggestion-item,.tag-item'));
  const exact=rows.filter(n=>{
   if(edNow.contains(n)||n.closest('button,a,[role=button],.recommend-topic')||n.querySelector('button,a,input'))return false;
   let label=n.querySelector('.name,.topic-name,.tag-name');
   if(!label&&!n.closest('[role=listbox],[class*=suggest],[class*=topic],#creator-panel-topic'))return false;
   return tagText(label||n)===tag&&visible(n);
  });
  return exact.length===1?exact[0]:null;
 }
 let stop=false;
 const cancel=e=>{if(e.isTrusted)stop=true};
 const events=['pointerdown','keydown','paste','compositionstart'];
 events.forEach(k=>document.addEventListener(k,cancel,true));
 const count=s=>s.tags.filter(t=>t.blue).length;
 function progress(s,round,i){
   window.webkit?.messageHandlers?.xhsTopics?.postMessage([count(s),names.length,round,i+1]);
 }
 const deadline=Date.now()+Math.min(120000,10000+names.length*7200);
 const active=()=>!stop&&Date.now()<deadline;
 async function attempt(i){
   const tag=names[i];
   edNow.focus();
   const state=current();
   if(!state||state.tags[i].blue||!active())return;
   const range=state.range(i);if(!range)return;
   const sel=getSelection();sel.removeAllRanges();sel.addRange(range);
   if(sel.toString()!==tag||!active()||!current())return;
   if(!document.execCommand('insertText',false,'#'))return;
   if(!document.execCommand('insertText',false,tag.slice(1))){
     if(!current()&&edNow.contains(sel.anchorNode)&&sel.isCollapsed&&sel.anchorNode.data?.slice(0,sel.anchorOffset).endsWith('#')){
       document.execCommand('undo');
     }
     stop=true;return;
   }
   let delay=80;
   const until=Date.now()+2700;
   while(Date.now()<until&&active()){
     await sleep(delay);delay=Math.min(250,delay+55);
     if(!active())return;
     const s=current();
     if(!s||s.tags[i].blue)return;

     if(!sel.isCollapsed||!edNow.contains(sel.anchorNode))return;
     const r=s.range(i);
     if(!r||!r.isPointInRange(sel.anchorNode,sel.anchorOffset))return;
     const row=choice(tag);if(!row)continue;
     row.dispatchEvent(new MouseEvent('mousedown',{bubbles:true,cancelable:true,button:0}));
     const after=current();
     if(active()&&after&&!after.tags[i].blue&&row.isConnected&&choice(tag)===row)row.click();
     // Wait only while the editor has not yet committed the selected topic.
     const commitEnd=Date.now()+1800;
     while(active()&&Date.now()<commitEnd){
       const updated=current();
       if(!updated||updated.tags[i].blue)return;
       await new Promise(resolve=>{
         const finish=()=>{watch.disconnect();clearTimeout(timer);resolve()};
         const watch=new MutationObserver(finish);
         const timer=setTimeout(finish,250);
         watch.observe(edNow,{childList:true,subtree:true,characterData:true});
       });
     }
     return;
   }
 }
 try{
   for(let round=0;round<3&&active();round++){
     for(let i=0;i<names.length&&active();i++){
       const s=current();if(!s)break;
       if(s.tags[i].blue)continue;
       if(!visible(edNow)||fields()[1].length!==1){stop=true;break}
       progress(s,round,i);
       await attempt(i);
       if(!active()||!current())break;
       edNow.blur();
       if(count(current()??s)<names.length)await sleep(130);
     }
     const s=current();
     if(!active()||!s||s.tags.every(t=>t.blue))break;
     await sleep(300);
   }
 }finally{edits.disconnect();events.forEach(k=>document.removeEventListener(k,cancel,true))}
 const result=scan();
 if(!matchesDraft(result))return '文字或页面有变动，已停止，请核对正文和话题。';
 const missing=result.tags.filter(t=>!t.blue).map(t=>t.name);
 return (stop?'已暂停。':'')+'已确认话题 '+(names.length-missing.length)+'/'+names.length+(missing.length?'，请手选：'+missing.join(' '):'，请核对后手动发布。');
}
if(topicsOnly)return await topics();

const pairs=[[t[0],headline],[b[0],copy]];
if(pairs.some(([el,s])=>read(el)&&!same(read(el),s)))return '编辑框中有其他内容，已停止，未覆盖。';
for(const [el,s] of pairs){
 if(!onPage()||!el.isConnected)return '页面变化，已停止。';
 if(same(read(el),s))continue;
 if(read(el))return '已有内容，未覆盖。';
 el.focus();
 if(el.isContentEditable){
 const range=document.createRange();range.selectNodeContents(el);range.collapse(true);
 const sel=getSelection();sel.removeAllRanges();sel.addRange(range);
 document.execCommand('insertText',false,s);
 }else{
 const proto=el.tagName==='INPUT'?HTMLInputElement.prototype:HTMLTextAreaElement.prototype;
 Object.getOwnPropertyDescriptor(proto,'value').set.call(el,s);
 el.dispatchEvent(new Event('input',{bubbles:true}));
 el.dispatchEvent(new Event('change',{bubbles:true}));
 }
 el.blur();await sleep(120);
}
if(!pairs.every(([el,s])=>el.isConnected&&same(read(el),s)))return '请核对文字是否完整。未点击发布。';
return '标题和正文已填。'+await topics();
