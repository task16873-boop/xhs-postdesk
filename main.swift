import Cocoa
struct Post:Decodable {
 let folder:String,images:[String],title:String,body:String
 var files:[URL] {images.map{FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(folder).appendingPathComponent($0)}}
}
let url=Bundle.main.url(forResource:"post",withExtension:"json")!
let post=try JSONDecoder().decode(Post.self,from:Data(contentsOf:url))
let images=post.files.compactMap{NSImage(contentsOf:$0)}
let valid=images.count==post.files.count && images.count>0
let official=URL(string:"https://creator.xiaohongshu.com/publish/publish?target=image")!
if CommandLine.arguments.contains("--check"){
 print(post.title.count,post.body.count,images.map{$0.size},post.images)
 exit(valid && post.title.count<=20 && post.body.count<=1000 ? 0:1)
}
let app=NSApplication.shared
if CommandLine.arguments.contains("--files-test"){print(filesOK());exit(filesOK() ? 0:1)}
if CommandLine.arguments.contains("--offline-test"){offlineTest();app.run();exit(1)}
let win=NSWindow(contentRect:NSRect(x:0,y:0,width:412,height:775),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
let base=win.contentView!;base.wantsLayer=true;base.layer?.backgroundColor=NSColor(srgbRed:0.98,green:0.965,blue:0.94,alpha:1).cgColor
let brown=NSColor(srgbRed:0.52,green:0.25,blue:0.13,alpha:1)
let ink=NSColor(srgbRed:0.17,green:0.13,blue:0.11,alpha:1)
@discardableResult func label(_ s:String,_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ size:CGFloat,_ weight:NSFont.Weight = .regular,_ color:NSColor = ink)->NSTextField {
 let v=NSTextField(wrappingLabelWithString:s)
 v.frame=NSRect(x:x,y:y,width:w,height:h);v.font = .systemFont(ofSize:size,weight:weight);v.textColor=color;base.addSubview(v);return v
}
let status=label("已载入 \(images.count) 张图。发布前请核对账号、首图和话题，并按平台要求标注 AI 生成内容。",20,3,380,44,12,.regular,brown)
class Grab:NSView,NSDraggingSource {
 var text:String?
 var start:NSPoint?
 override var acceptsFirstResponder:Bool{true}
 override func acceptsFirstMouse(for event:NSEvent?)->Bool{true}
 override func resetCursorRects(){addCursorRect(bounds,cursor:.openHand)}
 override func mouseDown(with e:NSEvent){start=e.locationInWindow}
 override func mouseUp(with e:NSEvent){
  if start != nil,let t=text {copyText(t)}
  start=nil
 }
 func copyText(_ t:String){
  let pb=NSPasteboard.general;pb.clearContents();pb.setString(t,forType:.string)
  status.stringValue=(t==post.title ? "标题":"正文和话题")+"已复制，在对应输入框按 ⌘V。"
 }
 override func mouseDragged(with e:NSEvent){
  guard let p=start,hypot(p.x-e.locationInWindow.x,p.y-e.locationInWindow.y)>3 else{return}
  start=nil
  var a=[NSDraggingItem]()
  let pos=convert(e.locationInWindow,from:nil)
  if let t=text {
   let item=NSDraggingItem(pasteboardWriter:t as NSString)
   let im=NSImage(size:NSSize(width:185,height:32),flipped:false){r in
    NSColor.white.setFill();r.fill()
    (String(t.prefix(14)) as NSString).draw(at:NSPoint(x:6,y:8),withAttributes:[.foregroundColor:ink]);return true }
   item.setDraggingFrame(NSRect(origin:pos,size:im.size),contents:im);a.append(item)
  } else {
   guard valid && post.files.allSatisfy({FileManager.default.fileExists(atPath:$0.path)}) else{status.stringValue="图片不完整，已停止拖放。";return}
   for (n,f) in post.files.enumerated(){
    let item=NSDraggingItem(pasteboardWriter:f as NSURL)
    item.setDraggingFrame(NSRect(x:pos.x+CGFloat(n*10),y:pos.y,width:54,height:72),contents:images[n]);a.append(item)
   }
  }
  beginDraggingSession(with:a,event:e,source:self)
 }
 func draggingSession(_ session:NSDraggingSession,sourceOperationMaskFor context:NSDraggingContext)->NSDragOperation{.copy}
}
func grab(_ y:Int,_ h:Int,_ t:String?=nil){
 let g=Grab(frame:NSRect(x:16,y:y,width:380,height:h));g.text=t;base.addSubview(g)
}
class Actions:NSObject,NSWindowDelegate {
 func windowWillClose(_ notification:Notification){NSApp.terminate(nil)}
 var web:WebDesk?
 @objc func prepare(){
 guard filesOK() else{status.stringValue="图片文件不全或路径变更，请检查成品目录。";return}
 if web==nil{web=WebDesk()}
 web?.show()
 }
 @objc func resumeDraft(){
 if web==nil{web=WebDesk()}
 web?.openDraft()
 }
 @objc func finder(){NSWorkspace.shared.activateFileViewerSelecting(post.files)}
 @objc func pin(_ b:NSButton){win.level = b.state == .on ? .floating:.normal}
}
let actions=Actions()
func button(_ s:String,_ x:Int,_ y:Int,_ w:Int,_ sel:Selector){
 let b=NSButton(title:s,target:actions,action:sel);b.frame=NSRect(x:x,y:y,width:w,height:32);b.bezelStyle = .rounded;base.addSubview(b)
}
win.title="XHS发帖助手";win.delegate=actions;win.level = .floating
win.appearance=NSAppearance(named:.aqua)
win.backgroundColor=NSColor(srgbRed:0.98,green:0.965,blue:0.94,alpha:1)
label("XHS发帖助手",20,728,255,25,14,.semibold,brown)
let pin=NSButton(checkboxWithTitle:"置顶",target:actions,action:#selector(Actions.pin(_:)));pin.frame=NSRect(x:333,y:733,width:65,height:23);pin.state = .on;base.addSubview(pin)
label(post.title.components(separatedBy:"｜").first.map { $0.count > 7 ? "图文预览" : $0 } ?? "XHS",19,681,226,40,28,.semibold)
button("填入官网",246,691,150,#selector(Actions.prepare))
label("已有草稿？右侧打开，不重传。",21,641,228,30,14,.medium,brown)
button("打开官网草稿",246,647,150,#selector(Actions.resumeDraft))
label("来源   "+URL(fileURLWithPath:post.folder).lastPathComponent,21,612,370,23,13,.medium,ink)
label("01    首图在前  ·  可整组拖动",20,575,270,27,15,.semibold)
button("定位成品",301,579,98,#selector(Actions.finder))
if valid {
 let strideWidth = min(95,380/images.count)
 for (n,im) in images.enumerated(){
  let v=NSImageView(frame:NSRect(x:20+n*strideWidth,y:453,width:strideWidth-6,height:115));v.image=im;v.imageScaling = .scaleProportionallyUpOrDown;base.addSubview(v)
 }
 grab(450,120)
}else{label("找不到完整图片组，请检查原文件夹。",20,483,370,50,15)}
label("02    标题",20,409,125,26,15,.semibold)
label("拖入输入框  /  单击复制",224,409,174,24,13,.regular,brown)
label(post.title,20,368,380,34,17,.medium)
grab(365,72,post.title)
label("03    正文和话题",20,322,180,26,15,.semibold)
label("拖入输入框  /  单击复制",224,322,174,24,13,.regular,brown)
let compactBody=post.body.replacingOccurrences(of:"\n\n",with:"\n")
let body=label(compactBody,20,55,374,259,14)
while body.sizeThatFits(NSSize(width:374,height:1000)).height>259 && body.font!.pointSize>11 {body.font = .systemFont(ofSize:body.font!.pointSize-0.5)}
grab(50,300,post.body)
app.setActivationPolicy(.regular)
win.center();win.makeKeyAndOrderFront(nil);app.activate(ignoringOtherApps:true);app.run()
