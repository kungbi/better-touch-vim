import AppKit

// The Dock icon and the menu bar glyph share the same tilt.
enum GestureIcon {
    private static let space = CGColorSpace(name: CGColorSpace.sRGB)!

    private static func color(_ rgb:Int, _ alpha:CGFloat = 1) -> CGColor {
        let channels=[16,8,0].map {CGFloat((rgb >> $0) & 255)/255}
        return CGColor(colorSpace:space,components:channels+[alpha])!
    }

    private static func p(_ x:CGFloat,_ y:CGFloat) -> CGPoint {CGPoint(x:x,y:y)}

    private static func wash(_ c:CGContext, _ colors:[CGColor], _ from:CGPoint, _ to:CGPoint) {
        let ramp=CGGradient(colorsSpace:space, colors:colors as CFArray, locations:nil)!
        c.drawLinearGradient(ramp,start:from,end:to,options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
    }

    private static let mouseTilt = -CGFloat.pi/8

    private static func mark(in c:CGContext, pixels:Int) {
        let small=pixels<=32
        let white=color(0xFAF9FF)
        c.setLineCap(.round)
        c.setLineJoin(.round)
        func stroke(_ points:[CGPoint], _ width:CGFloat, _ ink:CGColor) {
            c.setLineWidth(width)
            c.setStrokeColor(ink)
            c.addLines(between:points)
            c.strokePath()
        }
        // Two quiet motion trails behind a mouse angled in the swipe direction.
        c.translateBy(x:540,y:490)
        c.rotate(by:mouseTilt)
        let width:CGFloat=small ? 68:52
        let shell=CGRect(x:-161,y:-261,width:342,height:522)
        c.setLineWidth(width)
        c.setStrokeColor(white)
        c.addPath(CGPath(roundedRect:shell,cornerWidth:171,cornerHeight:171,transform:nil))
        c.strokePath()
        stroke([p(10,143),p(10,63)],width,color(0xC6A7FF))
        stroke([p(-282,158),p(-282,9)],width*0.86,white)
        if !small {stroke([p(-385,71),p(-385,15)],width*0.86,white)}
    }

    private static func tile() -> CGPath {
        let path=CGMutablePath()
        path.move(to:CGPoint(x:357,y:924))
        path.addLine(to:CGPoint(x:667,y:924))
        path.addCurve(to:CGPoint(x:924,y:667),control1:CGPoint(x:860,y:924),control2:CGPoint(x:924,y:860))
        path.addLine(to:CGPoint(x:924,y:357))
        path.addCurve(to:CGPoint(x:667,y:100),control1:CGPoint(x:924,y:164),control2:CGPoint(x:860,y:100))
        path.addLine(to:CGPoint(x:357,y:100))
        path.addCurve(to:CGPoint(x:100,y:357),control1:CGPoint(x:164,y:100),control2:CGPoint(x:100,y:164))
        path.addLine(to:CGPoint(x:100,y:667))
        path.addCurve(to:CGPoint(x:357,y:924),control1:CGPoint(x:100,y:860),control2:CGPoint(x:164,y:924))
        path.closeSubpath()
        return path
    }

    static func paint(_ c:CGContext,pixels:Int) {
        c.saveGState()
        defer {c.restoreGState()}
        let s=CGFloat(pixels)/1024
        c.setShouldAntialias(true)
        c.scaleBy(x:s,y:s)
        let outline=tile()
        c.saveGState()
        c.setShadow(offset:CGSize(width:0,height:-13*s),blur:18*s,color:color(0,0.32))
        c.addPath(outline);c.setFillColor(color(0x14141A));c.fillPath()
        c.restoreGState()
        c.addPath(outline);c.clip()
        wash(c,[color(0x34343F),color(0x1C1C24),color(0x101014)],p(276,940),p(612,108))
        if pixels>32 {
            c.saveGState()
            let rim=outline.copy(strokingWithWidth:10,lineCap:.round,lineJoin:.round,miterLimit:1)
            c.addPath(rim);c.clip()
            wash(c,[color(0xFFFFFF,0.23),color(0xFFFFFF,0.025),color(0,0.14)],p(512,924),p(512,100))
            c.restoreGState()
            c.setShadow(offset:CGSize(width:0,height:-10*s),blur:13*s,color:color(0,0.23))
        }
        if pixels<=32 {
            c.translateBy(x:512,y:512);c.scaleBy(x:1.10,y:1.10);c.translateBy(x:-512,y:-512)
        }
        mark(in:c,pixels:pixels)
    }

    // Draw in points so the two swipe marks and the wheel stay distinct at 1×.
    static let menuBar: NSImage = {
        let size = NSSize(width: 19, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.saveGState()
            defer { c.restoreGState() }
            c.translateBy(x: rect.minX, y: rect.minY)
            c.scaleBy(x: rect.width / size.width, y: rect.height / size.height)
            c.translateBy(x: 11.5, y: 8.9)
            c.rotate(by: mouseTilt)
            c.setFillColor(color(0))
            func capsule(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) {
                c.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: width, height: height),
                                 cornerWidth: width / 2, cornerHeight: width / 2, transform: nil))
            }
            capsule(-5.4, -7.9, 10.8, 15.8)
            capsule(-1, 0.75, 2, 4.7)
            // Leave a transparent wheel when macOS tints the silhouette.
            c.fillPath(using: .evenOdd)
            capsule(-9, -1.0, 1.65, 6.1)
            capsule(-11.8, -0.8, 1.65, 3.25)
            c.fillPath()
            return true
        }
        image.isTemplate = true
        return image
    }()

    static func bitmap(pixels:Int) -> NSBitmapImageRep {
        let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:pixels,pixelsHigh:pixels,bitsPerSample:8,
            samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        let context=NSGraphicsContext(bitmapImageRep:rep)!
        paint(context.cgContext,pixels:pixels)
        context.flushGraphics()
        return rep
    }

    static let toolbar: NSImage = {
        let image=NSImage(size:NSSize(width:36,height:36))
        let rep=bitmap(pixels:108)
        rep.size=image.size
        image.addRepresentation(rep)
        return image
    }()

    static func writeIconSet() throws {
        let root=URL(fileURLWithPath:"build/Icon.iconset",isDirectory:true)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        for factor in [1,2] {
            for size in [16,32,128,256,512] {
                let rep=bitmap(pixels:size*factor)
                let name="icon_\(size)x\(size)" + (factor==1 ? "" : "@2x") + ".png"
                guard let png=rep.representation(using:.png,properties:[:]) else {throw CocoaError(.fileWriteUnknown)}
                try png.write(to:root.appendingPathComponent(name),options:.atomic)
            }
        }
    }
}
