import SwiftUI

struct TicketRack:View {
    let d:RushDirector
    let layout:ServiceLayout

    var body:some View {
        let hud=d.hud
        // Keep the pinned ticket selected. The step belongs to the dish
        // actually being carried, including deliveries from the other roof.
        let carried=hud.orders.first{$0.id==hud.focus && $0.dish==hud.hint.dish}
            ?? hud.orders.first{$0.dish==hud.hint.dish}
        let guided=d.guidance ? (carried?.id ?? hud.focus):hud.focus
        VStack(spacing:5) {
            ScoreRail(d:d,layout:layout).frame(maxWidth:514)
            HStack(spacing:7) {
                ForEach(hud.orders) { order in
                    let solo=hud.orders.count==1
                    let focused=order.id==hud.focus
                    let wide=solo || (order.id==guided && layout.width>=352)
                    let step=order.id==carried?.id ? hud.hint.step:nil
                    let label=order.dish.title
                    Button {d.ticket(order.id)} label: {
                        KitchenChit(order:order,selected:focused,step:d.guidance ? step:nil,
                                    paused:d.style == .practice || hud.intro,large:solo,
                                    wide:wide,short:layout.compact,height:layout.ticketHeight)
                            .frame(maxWidth:solo ? min(311,layout.width-30) : .infinity)
                    }
                    .buttonStyle(Press())
                    .accessibilityLabel(label)
                    .accessibilityValue(d.style == .practice || hud.intro ? "" : "\(Int(ceil(Double(order.patience)/60))) seconds")
                    .accessibilityHint("Focus on this order")
                    .accessibilityAddTraits(focused ? .isSelected:[])
                    .accessibilityIdentifier("order.\(order.id)")
                }
            }
            .frame(height:layout.ticketHeight,alignment:.top)
            .padding(.horizontal,11)
        }
        .frame(width:min(742,layout.width))
    }
}

private struct ScoreRail:View {
    let d:RushDirector
    let layout:ServiceLayout

    var body:some View {
        let hud=d.hud
        let narrow=layout.width<370
        let height=layout.short ? CGFloat(36):layout.roomy ? 47:40
        let clockWidth = min(107,layout.width * (narrow ? 0.229:0.232))
        let goalWidth = min(106,layout.width * (narrow ? 0.219:0.225))
        let clock=timeLabel(hud.remaining)
        let hurry=d.style != .practice && hud.remaining<=15
        HStack(spacing:narrow ? 5:9) {
            Ornament(symbol:"pause.fill",label:"Pause",action:d.pause)
                .accessibilityIdentifier("rush.pause")
            HStack(spacing:5) {
                Image(systemName:d.style == .practice ? "infinity":hud.intro ? "pause.circle.fill":"timer")
                    .font(.bun(narrow ? 16:19,.black))
                    .foregroundStyle(hurry ? Color.white:Color.cherry)
                if d.style != .practice {
                    Text(clock)
                        .font(.bun(narrow ? 18:22,.black)).monospacedDigit()
                }
            }
            .frame(width:clockWidth,height:height)
            .foregroundStyle(hurry ? Color.white:Color.cocoa)
            .enamel(hurry ? .cherry:.vanilla,radius:22,depth:2)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel(d.style == .practice ? "Practice without a timer":hud.intro ? "The clock starts after your first bake":"Time left")
            .accessibilityValue(d.style == .practice ? "":clock)
            .accessibilityIdentifier("rush.clock")
            HStack(spacing:2) {
                if d.style == .practice {
                    Painting("plate",narrow ? 24:27)
                } else {
                    let size:CGFloat=narrow ? 15:17
                    ZStack {
                        ForEach(0..<3,id:\.self) { n in
                            let earned=n<hud.success
                            Painting("star",size)
                                .saturation(earned ? 1:0)
                                .opacity(earned ? 1:0.58)
                                .offset(x:n==0 ? 0:n==1 ? -size*0.41:size*0.41,
                                        y:n==0 ? -size*0.4:size*0.31)
                        }
                    }.frame(width:size*1.82)
                }
                if hud.success<3 && d.style != .practice {
                    Text("\(hud.served)/\(hud.orderGoal)").font(.bun(narrow ? 16:19,.black))
                } else {
                    Text("\(hud.served)").font(.bun(narrow ? 18:21,.black))
                    if hud.success==3 && d.style != .practice { Image(systemName:"checkmark").font(.bun(12,.black)) }
                }
            }.lineLimit(1).minimumScaleFactor(0.72)
                .frame(width:goalWidth-6,height:height)
                .padding(.horizontal,3)
                .enamel(.butter,radius:22,depth:2)
                .accessibilityElement(children:.ignore)
                .accessibilityLabel(d.style == .practice ? "Orders served":
                    "Orders served, \(hud.success) of 3 stars"+(hud.success<3 ? ", next star at \(hud.orderGoal)":""))
                .accessibilityValue("\(hud.served)")
                .accessibilityIdentifier("rush.served")
            HStack(spacing:narrow ? 2:4) {
                if hud.chain>1 {
                    HStack(spacing:1) {
                        Image(systemName:"flame.fill").font(.bun(narrow ? 13:15,.heavy))
                        Text("\(hud.chain)").font(.bun(narrow ? 13:15,.black))
                        Rectangle().fill(Color.caramel.opacity(0.24))
                            .frame(width:1,height:16).padding(.leading,2)
                    }.foregroundStyle(Color.cherry).fixedSize(horizontal:true,vertical:false)
                } else {
                    Image(systemName:"rosette").font(.bun(narrow ? 16:19,.heavy))
                        .foregroundStyle(Color.cherry)
                }
                Text(Language.en.number(hud.score))
                    .font(.bun(narrow ? 17:20,.black)).monospacedDigit()
                    .minimumScaleFactor(0.60)
            }
            .padding(.horizontal,narrow ? 4:6)
            .frame(maxWidth:.infinity,minHeight:height)
            .enamel(.vanilla,radius:22,depth:2)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("Score")
            .accessibilityValue("\(hud.score) points, chain of \(hud.chain)")
            .accessibilityIdentifier("rush.score")
        }
        .lineLimit(1).minimumScaleFactor(0.68)
        .padding(.horizontal,narrow ? 8:14)
        .frame(height:layout.rowHeight)
    }
}

func timeLabel(_ seconds:Int) -> String { String(format:"%d:%02d",seconds/60,seconds%60) }

/// Perforated order paper with a brass pin and a patience ribbon.
private struct ChitStock: Shape {
    func path(in rect:CGRect) -> Path {
        var p=Path()
        let r:CGFloat=11
        let edge=rect.maxY-4
        p.move(to:CGPoint(x:rect.minX+r,y:rect.minY))
        p.addLine(to:CGPoint(x:rect.maxX-r,y:rect.minY))
        p.addQuadCurve(to:CGPoint(x:rect.maxX,y:rect.minY+r),control:CGPoint(x:rect.maxX,y:rect.minY))
        p.addLine(to:CGPoint(x:rect.maxX,y:edge))
        let count=max(3,Int(rect.width/13.5))
        let width=rect.width/CGFloat(count)
        for i in 0..<count {
            let x=rect.maxX-CGFloat(i)*width
            p.addLine(to:CGPoint(x:x-width*0.5,y:rect.maxY))
            p.addLine(to:CGPoint(x:x-width,y:edge))
        }
        p.addLine(to:CGPoint(x:rect.minX,y:rect.minY+r))
        p.addQuadCurve(to:CGPoint(x:rect.minX+r,y:rect.minY),control:CGPoint(x:rect.minX,y:rect.minY))
        p.closeSubpath()
        return p
    }
}

private struct KitchenChit: View {
    let order:Ticket
    let selected:Bool
    let step:Int?
    let paused:Bool
    let large:Bool
    let wide:Bool
    let short:Bool
    let height:CGFloat

    var body:some View {
        let dish=order.dish
        let icon=large ? height*0.89 : min(height*0.547,height-34)
        let mark=selected ? Color.mintLeaf:Color.crust
        let accent=order.fraction<0.2 ? Color.cherry:order.fraction<0.48 ? Color.orange:Color.mintLeaf
        let slim=height<60
        VStack(spacing:large ? 1:2) {
            if large {
                HStack(spacing:10) {
                    Painting(dish.art,icon)
                        .frame(width:icon-2,height:height-20)
                    VStack(alignment:.leading,spacing:slim ? 1:4) {
                        Text(dish.title).font(.bun(slim ? 17:short ? 19:21,.black))
                        HStack(spacing:3) {
                            ForEach(Array(dish.steps.enumerated()),id:\.offset) { i,stepInfo in
                                if i>0 {Image(systemName:"chevron.right").font(.bun(9,.black)).foregroundStyle(Color.caramel)}
                                Text(stepInfo.verb)
                                    .font(.bun(short ? 13:15,step==i ? .black:.bold))
                                    .foregroundStyle(step==i ? Color.mintLeaf:Color.caramel)
                            }
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
            } else {
                if wide && !slim {
                    HStack(spacing:4) {
                        Painting(dish.art,icon)
                        if let step=step,dish.steps.indices.contains(step) {
                            Text(dish.steps[step].verb)
                                .font(.bun(14,.black)).foregroundStyle(Color.mintLeaf)
                        }
                    }.frame(height:height-38)
                } else {
                    Painting(dish.art,icon)
                        .frame(height:height-37)
                }
                Text(dish.title).font(.bun(short ? 14:15,selected ? .black:.heavy))
                    .foregroundStyle(Color.cocoa)
            }
            if !paused {
                GeometryReader { geo in
                    Capsule().fill(Color.cocoa.opacity(0.16))
                    Capsule().fill(accent)
                        .frame(width:max(0,geo.size.width*CGFloat(order.fraction)))
                }.frame(height:large ? 5:4)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.62)
        .padding(.horizontal,large ? 15:7)
        .padding(.top,large ? 4:2)
        .padding(.bottom,7)
        .frame(maxWidth:.infinity,minHeight:height,maxHeight:height)
        .background {
            ChitStock().fill(mark).offset(y:2)
                .shadow(color:.cocoa.opacity(0.20),radius:3,y:4)
            ChitStock().fill(selected ? Color(red:1,green:0.998,blue:0.962):Color.vanilla)
                .overlay(ChitStock().stroke(mark,style:StrokeStyle(lineWidth:selected ? 2.7:2,lineJoin:.round)))
        }
        .overlay(alignment:.top) {
            Capsule().fill(LinearGradient(colors:[.honey,Color(red:0.96,green:0.45,blue:0.08)],startPoint:.top,endPoint:.bottom))
                .overlay(Capsule().stroke(Color.crust,lineWidth:1.5))
                .frame(width:large ? 34:21,height:7).offset(y:-3)
        }
        .contentShape(.rect)
    }
}
