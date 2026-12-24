import AppKit
let _ = NSApplication.shared
let name=CommandLine.arguments[1],out=CommandLine.arguments[2]
let accent:NSColor = name=="PowerBar" ? .systemBlue : (name=="DropBar" || name=="ToolBar") ? .systemPurple : name=="NetBar" ? .systemGreen : name=="StatBar" ? .systemRed : name=="TokenBar" ? .systemOrange:.systemYellow
func render(_ file:String,_ w:Int,_ h:Int,_ scale:CGFloat,_ draw:()->Void)throws{
 let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w,pixelsHigh:h,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
 NSGraphicsContext.saveGraphicsState()
 NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:bitmap)
 NSGraphicsContext.current!.cgContext.scaleBy(x:scale,y:scale)
 draw()
 NSGraphicsContext.restoreGraphicsState()
 try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:file))
}
try render(out+"/bg.png",550,255,1){
 NSColor(white:0.96,alpha:1).setFill();NSRect(x:0,y:0,width:550,height:255).fill()
 let label="Trascina "+name+" in Applicazioni" as NSString
 let style:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:18,weight:.semibold),.foregroundColor:NSColor(white:0.13,alpha:1)]
 label.draw(at:NSPoint(x:(550-label.size(withAttributes:style).width)/2,y:205),withAttributes:style)
 let p=NSBezierPath()
 p.move(to:NSPoint(x:245,y:117));p.line(to:NSPoint(x:305,y:117));p.move(to:NSPoint(x:290,y:132));p.line(to:NSPoint(x:305,y:117));p.line(to:NSPoint(x:290,y:102))
 p.lineWidth=6;p.lineJoinStyle = .round;p.lineCapStyle = .round;accent.setStroke();p.stroke()
}
for size in [16,32,128,256,512]{
 for scale in [1,2]{
  let n=size*scale
  try render(out+"/App.iconset/icon_\(size)x\(size)"+(scale==1 ? "":"@2x")+".png",n,n,CGFloat(n)/1024){
   let path=NSBezierPath(roundedRect:NSRect(x:82,y:82,width:860,height:860),xRadius:194,yRadius:194)
   NSGradient(starting:NSColor(white:0.08,alpha:1),ending:NSColor(white:0.23,alpha:1))!.draw(in:path,angle:80)
   accent.setFill();accent.setStroke()
   if name=="ToolBar"{
    let mark=NSBezierPath()
    for i in 0...2{
     let x=CGFloat(310+i*202),y=CGFloat(i==1 ? 394:615)
     mark.move(to:NSPoint(x:x,y:265));mark.line(to:NSPoint(x:x,y:y-72))
     mark.move(to:NSPoint(x:x,y:y+72));mark.line(to:NSPoint(x:x,y:759))
     mark.appendOval(in:NSRect(x:x-62,y:y-62,width:124,height:124))
    }
    mark.lineWidth=57;mark.lineCapStyle = .round;mark.stroke()
   }else if name=="PowerBar" || name=="DropBar"{
    let mark=NSBezierPath()
    if name=="PowerBar"{
     mark.move(to:NSPoint(x:593,y:825))
     for (x,y) in [(306,456),(487,456),(431,199),(718,568),(537,568)]{mark.line(to:NSPoint(x:x,y:y))}
     mark.close();mark.lineJoinStyle = .round;mark.lineWidth=35;mark.fill();mark.stroke()
    }else{
     mark.move(to:NSPoint(x:255,y:450))
     for (x,y) in [(255,278),(769,278),(769,450)]{mark.line(to:NSPoint(x:x,y:y))}
     mark.move(to:NSPoint(x:512,y:790));mark.line(to:NSPoint(x:512,y:442))
     mark.move(to:NSPoint(x:373,y:581));mark.line(to:NSPoint(x:512,y:442));mark.line(to:NSPoint(x:651,y:581))
     mark.lineWidth=68;mark.lineJoinStyle = .round;mark.lineCapStyle = .round;mark.stroke()
    }
   }else if name=="NetBar"{
    for i in [0,1]{
     let x=CGFloat(371+i*282), y=CGFloat(i==0 ? 273:751), step=CGFloat(i==0 ? 1:-1)
     let arrow=NSBezierPath()
     arrow.move(to:NSPoint(x:x,y:1024-y));arrow.line(to:NSPoint(x:x,y:y))
     arrow.move(to:NSPoint(x:x-108,y:y+step*110));arrow.line(to:NSPoint(x:x,y:y));arrow.line(to:NSPoint(x:x+108,y:y+step*110))
     arrow.lineWidth=62;arrow.lineCapStyle = .round;arrow.lineJoinStyle = .round;arrow.stroke()
    }
   }else if name=="ClipBar"{
    let edge=NSBezierPath(roundedRect:NSRect(x:303,y:254,width:418,height:505),xRadius:65,yRadius:65)
    edge.lineWidth=46;edge.stroke()
    NSBezierPath(roundedRect:NSRect(x:397,y:701,width:230,height:116),xRadius:47,yRadius:47).fill()
    for y in [395,490,585]{NSBezierPath(roundedRect:NSRect(x:402,y:y,width:y==395 ? 143:220,height:40),xRadius:20,yRadius:20).fill()}
   }else{
    for i in 0..<3{NSBezierPath(roundedRect:NSRect(x:256+176*i,y:270,width:144,height:240+128*i),xRadius:33,yRadius:33).fill()}
   }
  }
 }
}
