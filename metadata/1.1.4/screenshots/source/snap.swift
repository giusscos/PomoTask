import Cocoa; import WebKit
// snap jobs.txt : lines "html<TAB>out.jpg<TAB>W<TAB>H"
class R: NSObject, WKNavigationDelegate {
  var jobs=[[String]](); var i=0; var w: WKWebView!; let win=NSWindow(contentRect:.zero,styleMask:.borderless,backing:.buffered,defer:false)
  func next(){ if i>=jobs.count{ print("done \(i)"); exit(0) }
    let j=jobs[i]; let f=NSRect(x:0,y:0,width:Double(j[2])!/2,height:Double(j[3])!/2)
    if w==nil { let c=WKWebViewConfiguration(); w=WKWebView(frame:f,configuration:c); w.navigationDelegate=self }
    w.frame=f; let u=URL(fileURLWithPath:j[0]); w.loadFileURL(u,allowingReadAccessTo:URL(fileURLWithPath:FileManager.default.currentDirectoryPath).deletingLastPathComponent().deletingLastPathComponent()) }
  func webView(_ v:WKWebView,didFinish n:WKNavigation!){
    v.callAsyncJavaScript("await document.fonts.ready; await Promise.all([...document.images].map(i=>i.decode().catch(()=>{}))); await new Promise(r=>setTimeout(r,120)); return 1",arguments:[:],in:nil,in:.page){ _ in
      let j=self.jobs[self.i]; let c=WKSnapshotConfiguration(); c.rect=v.bounds; c.afterScreenUpdates=true
      v.takeSnapshot(with:c){ _,_ in DispatchQueue.main.asyncAfter(deadline:.now()+0.15){ v.takeSnapshot(with:c){ img,e in
        guard let img=img else { print("FAIL",j[1],e as Any); self.i+=1; self.next(); return }
        let W=Int(j[2])!,H=Int(j[3])!; if self.i==0 { print("native",img.cgImage(forProposedRect:nil,context:nil,hints:nil)!.width,"want",W) }; let ctx=CGContext(data:nil,width:W,height:H,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.interpolationQuality = .high; var r=NSRect(origin:.zero,size:img.size); let cg=img.cgImage(forProposedRect:&r,context:nil,hints:nil)!
        ctx.draw(cg,in:CGRect(x:0,y:0,width:W,height:H)); let rep=NSBitmapImageRep(cgImage:ctx.makeImage()!)
        try! rep.representation(using:.jpeg,properties:[.compressionFactor:0.94])!.write(to:URL(fileURLWithPath:j[1])); self.i+=1; self.next() } } } } }
}
let a=NSApplication.shared; a.setActivationPolicy(.prohibited); let r=R()
r.jobs=try! String(contentsOfFile:CommandLine.arguments[1],encoding:.utf8).split(separator:"\n").map{$0.split(separator:"\t").map(String.init)}
DispatchQueue.main.async{ r.next() }; a.run()
