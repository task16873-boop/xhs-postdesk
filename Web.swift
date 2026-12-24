import Cocoa
import WebKit
let fillJS=try! String(contentsOf:Bundle.main.url(forResource:"fill",withExtension:"js")!,encoding:.utf8)
func filesOK()->Bool {
 valid && post.files.enumerated().allSatisfy{ idx,u in
 u.lastPathComponent.hasPrefix(String(format:"%02d-",idx+1)) && u.resolvingSymlinksInPath()==u && FileManager.default.isReadableFile(atPath:u.path)
 }
}
func payload(_ retry:Bool)throws->[String:Any]{
 let pics:[[String:String]]=retry ? []:try post.files.map{["name":$0.lastPathComponent,"data":try Data(contentsOf:$0).base64EncodedString()]}
 return ["pics":pics,"topicsOnly":false,"retry":retry,"headline":post.title,"copy":post.body]
}
private final class TopicProgress:NSObject,WKScriptMessageHandler {
 weak var desk:WebDesk?
 init(_ desk:WebDesk){self.desk=desk}
 func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage){
 guard let d=desk,d.busy,d.editor,message.frameInfo.isMainFrame,
 message.frameInfo.securityOrigin.host=="creator.xiaohongshu.com",
 let a=message.body as? [Int],a.count==4,a[1]>0,a[0]>=0,a[0]<=a[1],a[3]>0,a[3]<=a[1] else{return}
 let step=a[2]==0 ? "识别" : "重试"
 d.info.stringValue="已确认 \(a[0])/\(a[1]) 个话题，正在\(step)第 \(a[3]) 个。操作网页会暂停。"
 }
}
class WebDesk:NSObject,WKNavigationDelegate,NSWindowDelegate {
 let window=NSWindow(contentRect:NSRect(x:0,y:0,width:1050,height:775),styleMask:[.titled,.closable,.resizable,.miniaturizable],backing:.buffered,defer:false)
 let browser:WKWebView = {
 let config=WKWebViewConfiguration()
 config.websiteDataStore = .default()
 return WKWebView(frame:NSRect(x:0,y:0,width:1050,height:704),configuration:config)
 }()
 let info=NSTextField(wrappingLabelWithString:"正在打开小红书官网，等待图文编辑页。")
 let fill=NSButton(title:"一键填入图文",target:nil,action:nil)
 let retry=NSButton(title:"只补文字",target:nil,action:nil)
 let topicButton=NSButton(title:"一键识别话题",target:nil,action:nil)
 var sent=false,waiting=false,busy=false
 var ticket=0
 override init(){
 super.init()
 browser.configuration.userContentController.add(TopicProgress(self),name:"xhsTopics")
 window.delegate=self;window.isReleasedWhenClosed=false;window.title="XHS  ·  小红书创作服务平台  |  最后由你手动发布"
 window.minSize=NSSize(width:800,height:550)
 let root=window.contentView!
 browser.autoresizingMask=[.width,.height];browser.navigationDelegate=self;root.addSubview(browser)
 info.frame=NSRect(x:413,y:712,width:625,height:48);info.autoresizingMask=[.width,.minYMargin];root.addSubview(info)
 for (idx,bt) in [fill,retry,topicButton].enumerated(){
 bt.frame=NSRect(x:10+idx*132,y:724,width:130,height:36);bt.target=self;bt.action = #selector(start(_:));bt.autoresizingMask=[.minYMargin];root.addSubview(bt)
 }
 window.center()
 }
 func openDraft(){
 win.level = .normal;pin.state = .off
 waiting=false;ticket+=1
 window.makeKeyAndOrderFront(nil)
 if browser.url==nil{browser.load(URLRequest(url:official))}
 if !busy {info.stringValue="请先恢复官网已保存的草稿，再点「一键识别话题」。不会自动填入。"}
 }
 func show(){
 win.level = .normal;pin.state = .off
 window.makeKeyAndOrderFront(nil)
 guard !sent && !busy && !waiting else{return}
 waiting=true;ticket+=1
 let key=ticket
 info.stringValue="正在打开官网。填入后请核对账号、图片顺序和话题。"
 if browser.url==nil || (!editor && !browser.isLoading){browser.load(URLRequest(url:official))}
 waitForEditor(key,0)
 }
 var editor:Bool{
 guard let u=browser.url else{return false}
 return u.scheme=="https" && u.host=="creator.xiaohongshu.com" && ["/publish/publish","/publish/publish/"].contains(u.path)
 }
 func windowWillClose(_ notification:Notification){ticket+=1;waiting=false}
 func waitForEditor(_ key:Int,_ n:Int){
 guard waiting,key==ticket,window.isVisible else{return}
 if !browser.isLoading && browser.url?.path.hasPrefix("/login")==true {
 waiting=false;info.stringValue="登录状态已过期。请在官网登录后点击「一键填入图文」。";return
 }
 if n>=45{waiting=false;info.stringValue="请确认已登录并选中上传图文，再点击「一键填入图文」。";return}
 let later={ [weak self] in self?.waitForEditor(key,n+1);return () }
 if !editor || browser.isLoading {DispatchQueue.main.asyncAfter(deadline:.now()+0.4,execute:later);return}
 browser.evaluateJavaScript("Array.from(document.querySelectorAll('input[type=file]')).filter(e=>e.multiple && !e.disabled && /image|png|jpe?g/i.test(e.accept) && !/video/i.test(e.accept)).length===1"){ [weak self] ok,_ in
 guard let self=self,self.waiting,self.ticket==key,self.window.isVisible else{return}
 if ok as? Bool == true && self.editor {self.start(self.fill)}
 else {DispatchQueue.main.asyncAfter(deadline:.now()+0.4,execute:later)}
 }
 }
 func webView(_ webView:WKWebView,didFailProvisionalNavigation navigation:WKNavigation!,withError error:Error){info.stringValue="官网未载入，关闭重试。"+error.localizedDescription}
 func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void){
 if action.targetFrame?.isMainFrame==true {
 let u=action.request.url
 guard u?.scheme=="https",let h=u?.host,h=="xiaohongshu.com" || h.hasSuffix(".xiaohongshu.com") else {decisionHandler(.cancel);return}
 }
 decisionHandler(.allow)
 }
 @objc func start(_ button:NSButton){
 guard !busy else{return}
 waiting=false;ticket+=1
 guard editor else{info.stringValue="请先在官方创作服务平台登录，进入上传图文页。";return}
 guard button===topicButton || filesOK() else{info.stringValue="成品不全或路径变化，未上传。";return}
 let textOnly=button !== fill
 if !textOnly && sent {info.stringValue="本次已尝试上传，防止重复，请检查页面或只补文字。";return}
 do{
 var args=try payload(textOnly)
 args["topicsOnly"]=button===topicButton
 topicButton.isEnabled=false
 busy=true;fill.isEnabled=false;retry.isEnabled=false
 info.stringValue="正在识别文末话题，漏项会自动重试。请稍候，操作网页会暂停。"
 if !textOnly{sent=true}
 browser.callAsyncJavaScript(fillJS,arguments:args,in:nil,in:.page){[weak self] result in
 guard let self=self else{return}
 self.busy=false;self.topicButton.isEnabled=true;self.retry.isEnabled=true
 switch result{
 case .success(let v):
 let msg=v as? String ?? "请核对页面。"
 self.info.stringValue=msg
 if msg.contains("未上传") || msg.contains("请先登录"){self.sent=false}
 case .failure(_):self.info.stringValue=button===self.topicButton ? "识别中断，请核对文末话题。" : "页面未能确认填入。请先核对已有图片，再用拖放补充。"
 }
 self.fill.isEnabled = !self.sent
 }
 }catch{info.stringValue="读取图片失败，未上传。"}
 }
}
