import AppKit
let path=URL(fileURLWithPath:CommandLine.arguments[1])
try FileManager.default.createDirectory(at:path,withIntermediateDirectories:true)
for scale in [1,2] {
    for pts in [16,32,128,256,512] {
        let side=pts*scale
        let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:side,pixelsHigh:side,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:bitmap)
        let t=NSAffineTransform()
        t.scale(by:CGFloat(side)/1024)
        t.concat()
        let tile=NSBezierPath(roundedRect:NSRect(x:76,y:76,width:872,height:872),xRadius:208,yRadius:208)
        NSColor(srgbRed:156/255,green:203/255,blue:1,alpha:1).setFill()
        tile.fill()
        NSColor(srgbRed:18/255,green:22/255,blue:28/255,alpha:1).setFill()
        for (i,h) in [150,300,514,252,412].enumerated() {
            NSBezierPath(roundedRect:NSRect(x:185+i*107,y:515-h/2,width:72,height:h),xRadius:36,yRadius:36).fill()
        }
        NSColor(srgbRed:219/255,green:33/255,blue:21/255,alpha:1).setFill()
        NSBezierPath(ovalIn:NSRect(x:721,y:444,width:142,height:142)).fill()
        NSGraphicsContext.restoreGraphicsState()
        let file="icon_\(pts)x\(pts)"+(scale==2 ? "@2x":"")+".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:path.appendingPathComponent(file))
    }
}
