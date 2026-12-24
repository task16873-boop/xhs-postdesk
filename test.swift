import Cocoa
import WebKit
private var testBrowser:WKWebView?
private final class TestProgress:NSObject,WKScriptMessageHandler {
 var samples=[[Int]]()
 func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage){
   if let a=message.body as? [Int],a.count==4{samples.append(a)}
 }
}
func offlineTest(){
 let conf=WKWebViewConfiguration();conf.websiteDataStore = .nonPersistent()
 let progress=TestProgress();conf.userContentController.add(progress,name:"xhsTopics")
 let w=WKWebView(frame:NSRect(x:0,y:0,width:900,height:700),configuration:conf);testBrowser=w
 w.loadHTMLString("""
 <style>.content-hide{display:none}</style><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
 <input type=file accept="image/png" multiple><input placeholder="填写标题"><div contenteditable="true" class="tiptap" style="min-height:100px"></div>
 """,baseURL:nil)
 DispatchQueue.main.asyncAfter(deadline:.now()+1.4){
 let body=fillJS.replacingOccurrences(of:"if(!onPage()) return",with:"if(false) return").replacingOccurrences(of:"const onPage=()=>location.origin",with:"const onPage=()=>true || location.origin")
 let script="const run=async()=>{"+body+"};"+"""
 let origCopy=copy;copy=copy.split("#")[0].trim();let once=await run();let names=Array.from(document.querySelector('input').files,f=>f.name);
 let again=await run();document.querySelector('[placeholder]').value='已有草稿';retry=true;let safe=await run();
 const editor=document.querySelector('.tiptap');
 const draft=document.querySelector('[placeholder]').value;
 topicsOnly=true;
 editor.innerHTML='保留改过的正文 <a class="tiptap-topic">#甲</a> #乙 #丙';
 copy='#甲 #乙 #丙';
 const list=document.createElement('div');document.body.append(list);
 let clicks=0;
 editor.oninput=()=>{
   list.innerHTML='<div class="item"><span class="name">#乙加长</span></div><div class="item"><span class="name">#乙</span></div>';
   list.firstChild.onclick=()=>clicks+=100;
   list.lastChild.onclick=()=>{
    clicks++;editor.innerHTML=editor.innerHTML.replace('#乙','<a class="tiptap-topic">#乙</a>');list.innerHTML='';
   };
 };
 const topicResult=await run();
 const firstText=editor.textContent,firstClicks=clicks;
 function blue(tag){
   const a=document.createElement('a');a.className='tiptap-topic';a.contentEditable='false';
   a.dataset.topic=JSON.stringify({name:tag.slice(1),type:'topic'});
   a.textContent=tag;
   const span=document.createElement('span');span.className='content-hide';span.textContent='[话题]#';
   a.append(span);return a.outerHTML+'&nbsp;';
 }
 editor.innerHTML='<p>不要改 #正文 内容</p><p>'+blue('#甲')+' #乙 #丙 #丁 #戊 #己</p>';
 let tries=0;
 editor.oninput=e=>{
   if(!['乙','丙','丁','戊','己'].includes(e.data))return;
   const tag='#'+e.data;
   list.innerHTML='';
   if(tag==='#丙'&&++tries===1)return;
   setTimeout(()=>{
     list.innerHTML='<div class="item"><span class="name">'+tag+'</span></div>';
     list.firstChild.onclick=()=>{
       clicks++;list.innerHTML='';
       setTimeout(()=>{editor.innerHTML=editor.innerHTML.replace(tag,blue(tag))},460);
     };
   },180);
 };
 const batch=await run();
 if(!batch.includes('6/6')||tries!==2||clicks!==6||editor.querySelectorAll('a[data-topic] .content-hide').length!==6||!editor.textContent.startsWith('不要改 #正文 内容'))return ['批量失败',batch,String(tries),String(clicks),editor.innerHTML,'','',''];
 const repeat=await run();
 if(!repeat.includes('6/6')||clicks!==6)return ['重复失败',repeat,'','','','','',''];
 const actual=['#旅行记录','#周末散步','#山间小路','#蓝天白云','#城市风景','#随手拍'];
 editor.innerHTML='<p>保留正文和字面 [话题]#</p><p>'+actual.join(' ')+'</p>';
 let selected=[];
 editor.oninput=e=>{
   const tag='#'+e.data;
   if(!actual.includes(tag))return;
   list.innerHTML='<div class="item"><span class="name">'+tag+'</span></div>';
   list.firstChild.onclick=()=>{
     selected.push(tag);list.innerHTML='';
     editor.innerHTML=editor.innerHTML.replace(tag,blue(tag));
   };
 };
 const all=await run();
 if(!all.includes('6/6')||selected.join('|')!==actual.join('|')||editor.querySelectorAll('a[data-topic]').length!==6||editor.firstChild.textContent!=='保留正文和字面 [话题]#')return ['六话题失败',all,selected.join('|'),editor.innerHTML,'','','',''];
 const checks=[];
 document.querySelector('[placeholder]').remove();
 for(const n of [0,1,5,8]){
   selected=[];
   const tags=Array.from({length:n},(_,i)=>'#话题'+(i+1));
   actual.splice(0,actual.length,...tags);
   editor.innerHTML='<p>保留 #正文 内容</p><p>'+tags.slice(0,3).join(' ')+'</p><p>'+tags.slice(3).join(' ')+'</p>';
   const result=await run();
   if(!(n?result.includes(n+'/'+n):result.includes('没有找到'))||selected.join('|')!==tags.join('|')||editor.querySelectorAll('a[data-topic]').length!==n||editor.firstChild.textContent!=='保留 #正文 内容')return ['数量失败',result,selected.join('|'),editor.innerHTML,'','','',''];
   checks.push(result);
 }
 editor.innerHTML='<p>原文</p><p>#乙 #丙</p>';
 editor.oninput=()=>{editor.firstChild.textContent='手动修改';};
 const changed=await run();
 if(!changed.includes('已停止')||editor.firstChild.textContent!=='手动修改')return ['保护失败',changed,'','','','','',''];
 return [once,again,safe,names.join('|'),draft,topicResult,firstClicks+'',firstText,batch,repeat,all,checks.join('|'),changed];
 """
 w.callAsyncJavaScript(script,arguments:try! payload(false),in:nil,in:.page){r in
 print(r);print("progress",progress.samples)
 guard progress.samples.contains([4,5,0,5]),progress.samples.contains([7,8,0,8]) else{exit(1)}
 if case .success(let v)=r,let a=v as? [String],a[0].contains("已填"),a[1].contains("未覆盖"),a[2].contains("未覆盖"),a[3]==post.images.joined(separator:"|"),a[4]=="已有草稿",a[5].contains("2/3"),a[6]=="1",a[7]=="保留改过的正文 #甲 #乙 #丙"{exit(0)}
 exit(1)
 }
 }
}
