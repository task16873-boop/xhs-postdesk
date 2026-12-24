import Cocoa
let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures/XHS-Demo")
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
let file = dir.appendingPathComponent("01-sample.png")
if !FileManager.default.fileExists(atPath: file.path) {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil, pixelsWide:720, pixelsHigh:960,
        bitsPerSample:8, samplesPerPixel:4, hasAlpha:true, isPlanar:false,
        colorSpaceName:.deviceRGB, bytesPerRow:0, bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:bitmap)
    NSColor(calibratedRed:0.10,green:0.19,blue:0.34,alpha:1).setFill()
    NSRect(x:0,y:0,width:720,height:960).fill()
    ("XHS  /  DEMO" as NSString).draw(at:NSPoint(x:60,y:450),withAttributes:[.font:NSFont.boldSystemFont(ofSize:70),.foregroundColor:NSColor.white])
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using:.png,properties:[:])!.write(to:file,options:.withoutOverwriting)
}
