// Draws the frames of each cat held by the nape, which the Pet Cats Pack doesn't have.
// Each cat keeps its own head, taken from Idle.png. Run from the project folder:
//   swiftc Support/hang.swift -o build/hang && build/hang
// Hang.png is 14 frames of 26 x 26: the feet swung from 3 pixels behind to 3 ahead, each with two poses of the legs.
import AppKit
import ImageIO
import UniformTypeIdentifiers
let root = "Support/Cat/"
let N=26, H=26
// Facing right, held at the nape. M back, D middle, L belly, F front leg, G far leg, H hind leg, P paw, Q far paw, T tail, U its tip
let body=[
"......M....",
"......MM...",
".....MMMM..",
".....MMMMM.",
"....MMMMMMM",
"....MMMMDDD",
"...MMMMDDDL",
"...MMMDDDDL",
"...MMMDDDL.",
"..MMMDDDDL.",
"..MMMDDDL..",
"..MMMDDDL..",
"..MMMDDL...",
"..MMHHHH...",
"..MHHHHHH..",
"..MHHHHHHH.",
"...MHHHHHH.",
"....MHHHH..",
]
// Two poses of each leg, as steps from the hip, 2 pixels wide
let front:[[(Int,Int)]] = [[(0,0),(0,1),(1,2),(1,3),(1,4),(2,5)],[(0,0),(1,1),(2,2),(2,3),(2,4),(2,5)]]
let far:[[(Int,Int)]]   = [[(1,0),(2,1),(2,2),(3,3),(3,4)],[(1,0),(1,1),(2,2),(2,3),(2,4)]]
let hind:[[(Int,Int)]]  = [[(0,0),(1,1),(1,2),(1,3),(2,4)],[(0,0),(1,1),(2,2),(2,3),(3,4)]]
let hfar:[[(Int,Int)]]  = [[(1,0),(2,1),(3,2),(3,3)],[(1,0),(1,1),(2,2),(2,3)]]
struct Look { var c:[Character:UInt32]; var head:(x:Int,y:Int,w:Int,h:Int) }
let looks:[Look]=[
 .init(c:["M":0x9b7521,"D":0x8f6c1f,"L":0xb59858,"F":0x9b7521,"G":0x6b5012,"H":0x95701f,"P":0xd6c295,"Q":0xb59858,"T":0x88671c,"U":0x9b7521],head:(20,3,6,7)),
 .init(c:["M":0x2d3131,"D":0x1d2020,"L":0x1d2020,"F":0x2d3131,"G":0x121414,"H":0x272b2b,"P":0x2d3131,"Q":0x171919,"T":0x1d2020,"U":0x171919],head:(20,3,6,7)),
 .init(c:["M":0xd5d5d5,"D":0xc2c2c2,"L":0xc2c2c2,"F":0x625956,"G":0x554c48,"H":0x625956,"P":0x836e67,"Q":0x6e5c56,"T":0x5d5b5b,"U":0x5d5b5b],head:(19,3,7,7)),
 .init(c:["M":0x6c6c6c,"D":0x5c5b5b,"L":0xac8475,"F":0xac8475,"G":0x906f63,"H":0xac8475,"P":0xc7a79b,"Q":0xac8475,"T":0x5c5b5b,"U":0x6c6c6c],head:(20,2,6,8)),
 .init(c:["M":0xd1d1d1,"D":0xd1d1d1,"L":0xe6e6e6,"F":0xb4b4b4,"G":0x7e7e7e,"H":0xb4b4b4,"P":0xd1d1d1,"Q":0x8d8d8d,"T":0x7f766b,"U":0xd1d1d1],head:(18,0,7,9)),
 .init(c:["M":0x848484,"D":0xa0a0a0,"L":0xc0c0c0,"F":0xa8a9a9,"G":0x666666,"H":0xa0a0a0,"P":0xd6d6d6,"Q":0x848484,"T":0x848484,"U":0xa8a9a9],head:(20,3,6,7)),
 .init(c:["M":0xe4ddd1,"D":0xc9c0b2,"L":0xede7dc,"F":0xe4ddd1,"G":0x958c80,"H":0xd9d1c4,"P":0xe9e2d5,"Q":0xb0a698,"T":0xc6bdaf,"U":0xd9d1c4],head:(20,3,6,7)),
 .init(c:["M":0xec8f2e,"D":0xd97c22,"L":0xf6e3c6,"F":0xec8f2e,"G":0x99541a,"H":0xd97c22,"P":0xfdf3e2,"Q":0xc4691a,"T":0xc4691a,"U":0x2c221d],head:(20,3,6,7)),
 .init(c:["M":0xe0b26e,"D":0xcf9d58,"L":0xf5e2bd,"F":0xe0b26e,"G":0x966a34,"H":0xd6a660,"P":0xf8ead0,"Q":0xf5e2bd,"T":0xb98846,"U":0x5f3d22],head:(20,3,6,7)),
]
func pix(_ cat:Int)->NSBitmapImageRep { NSBitmapImageRep(data:try! Data(contentsOf:URL(fileURLWithPath:root+"\(cat)/Idle.png")))! }
let ox=5
/// sway: how many pixels the feet swing. pose: which legs. tail: its own swing.
func frame(_ cat:Int,sway:Double,pose:Int,tail:Double)->[UInt32?] {
 var px=[UInt32?](repeating:nil,count:N*H); let l=looks[cat-1]
 func lean(_ y:Int)->Int { let t=max(0,Double(y-3))/18; return Int((sway*pow(t,1.2)).rounded()) }
 func color(_ ch:Character,_ x:Int,_ y:Int)->UInt32 {
  if cat==5, "MD".contains(ch), [4,5,6,7,11,12].contains(y), x<6+(y%2) { return 0xc3bab2 }
  if cat==6, "MD".contains(ch), y>2, y%3==0 || (y%3==1 && x%3==0) { return 0x4f4f4f }
  if cat==6, "FT".contains(ch), y%3==1 { return 0x4f4f4f }
  if cat==8, "MD".contains(ch), y>2, y%3==0 || (y%3==1 && x%3==0) { return 0x2c221d }
  if cat==8, "FT".contains(ch), y%3==1 { return 0x2c221d }
  if cat==9, "MD".contains(ch), y>4, (x+y*2)%5==0 { return 0xc08a48 }
  if cat==7, "M".contains(ch), 2...6 ~= y, x<6 { return 0x87838a }
  if cat==7, "M".contains(ch), 7...14 ~= y, x<5 { return x<4 ? 0xdd9440 : 0xc27c30 }
  return l.c[ch]! }
 func set(_ x:Int,_ y:Int,_ ch:Character) { let X=x+ox+lean(y); if X>=0,X<N,y>=0,y<H { px[y*N+X]=color(ch,x,y) } }
 func leg(_ hx:Int,_ hy:Int,_ pts:[(Int,Int)],_ c:Character,_ p:Character) { for (i,q) in pts.enumerated() { let e=i==pts.count-1; set(hx+q.0,hy+q.1,e ? p:c); set(hx+q.0+1,hy+q.1,e ? p:c) } }
 leg(9,8,far[pose],"G","Q"); leg(8,16,hfar[pose],"G","Q")
 // tail hangs from the rump and curls at the tip
 for i in 0..<9 { let bend=tail*pow(Double(i)/8,1.6)*3, x=2+Int(bend.rounded()), y=15+i
  set(x,y,i>6 ? "U":"T"); if cat==5 || i<2 { set(x-1,y,i>6 ? "U":"T"); if cat==5 && i>2 { set(x+1,y,i>6 ? "U":"T") } } }
 for (y,r) in body.enumerated() { for (x,ch) in r.enumerated() where ch != "." { set(x,y,ch) } }
 leg(8,9,front[pose],"F","P"); leg(7,16,hind[pose],"H","P")
 let b=pix(cat), h=l.head
 for y in 0..<h.h { for x in 0..<h.w { let c=b.colorAt(x:10+h.x+x,y:14+h.y+y)!; if c.alphaComponent>0.5 {
   let X=ox+9+x-(h.w==7 ? 1:0), Y=y+(10-h.h)-(cat==5 ? 0:2)
   if X<N,Y>=0 { px[Y*N+X]=UInt32(c.redComponent*255+0.5)<<16|UInt32(c.greenComponent*255+0.5)<<8|UInt32(c.blueComponent*255+0.5) } } } }
 return px }

let c = CGContext(data: nil, width: N * 14, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
for cat in 1...9 {
 c.clear(CGRect(x: 0, y: 0, width: N * 14, height: H))
 for n in 0..<14 { let sway = Double(n / 2 - 3), px = frame(cat, sway: sway, pose: n % 2, tail: 0.15 - sway * 0.25)
  for y in 0..<H { for x in 0..<N { if let v = px[y * N + x] {
   c.setFillColor(CGColor(srgbRed: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1))
   c.fill(CGRect(x: n * N + x, y: H - 1 - y, width: 1, height: 1)) } } } }
 let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: root + "\(cat)/Hang.png") as CFURL, UTType.png.identifier as CFString, 1, nil)!
 CGImageDestinationAddImage(d, c.makeImage()!, nil)
 CGImageDestinationFinalize(d)
}
