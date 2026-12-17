import SwiftUI

/// The wheel and the visible service lane both operate on the one selected
/// chef. A path drawn by taps can continue while the player switches chefs.
struct ChefControls:View {
    let d:RushDirector
    let layout:ServiceLayout
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl

    var body:some View {
        let hud=d.hud
        let size=layout.wheelSize
        let reversed=d.desk.prefs.leftHanded == true
        VStack(spacing:layout.compact ? 5:10) {
            ServiceLane(d:d,layout:layout).frame(maxWidth:506)
            HStack(spacing:0) {
                if reversed { actionGroup(size,hud) }
                if !reversed { wheel(size) }
                Spacer(minLength:4)
                exchange(size,hud)
                Spacer(minLength:4)
                if reversed { wheel(size) }
                if !reversed { actionGroup(size,hud) }
            }.padding(.horizontal,layout.compact ? 12:layout.roomy ? 34:15)
                .frame(height:size)
        }.frame(height:layout.dockHeight)
    }

    @ViewBuilder private func wheel(_ size:CGFloat) -> some View {
        if voiceOver || switchControl {
            Button {
                if d.team == nil {d.showRecipes()} else {d.pause()}
            } label: {
                VStack(spacing:2) {
                    Painting(d.team == nil ? "journal":"toque",size*0.49)
                    Text(d.team == nil ? "Recipes":"Pause").font(.bun(14,.heavy))
                }
                .frame(width:size*0.9,height:size*0.9)
                .enamel(.vanilla,radius:size/2)
            }.buttonStyle(Press())
        } else {
            KitchenWheel(size:size,cook:d.hud.chosen) { vector in d.action(.stick(vector)) }
        }
    }

    private func exchange(_ size:CGFloat,_ hud:ServiceHUD)->some View {
        let other=1-hud.chosen
        let solo=d.team == nil
        return Button {
            if solo {d.toggleChef()}
            else {d.signalsOpen.toggle()}
        } label: {
            VStack(spacing:0) {
                Painting(other==0 ? "friend0":"friend4",min(55,size*0.51))
                    .frame(height:min(44,size*0.43))
                HStack(spacing:3) {
                    Image(systemName:solo ? "arrow.left.arrow.right":"bubble.left.fill")
                        .font(.bun(layout.short ? 11:13,.black))
                    Text(solo ? "Swap":"Signal").font(.bun(layout.short ? 14:16,.black))
                }
                .padding(.horizontal,8)
                .frame(height:layout.compact ? 24:27)
                .enamel(.vanilla,radius:14,depth:2)
            }
            .padding(.horizontal,3).padding(.vertical,4)
            .contentShape(.rect)
        }
        .buttonStyle(SweetPress())
        .accessibilityLabel(solo ? "Switch to \(hud.chefs[other])":"Signal \(hud.chefs[other])")
        .accessibilityValue(hud.items[other]?.title ?? "Empty hands")
        .accessibilityIdentifier(solo ? "rush.switch":"rush.signal")
    }

    private func actionGroup(_ size:CGFloat,_ hud:ServiceHUD) -> some View {
        let chosen=hud.chosen
        let small:CGFloat=layout.compact ? 44:layout.roomy ? 58:49
        let large:CGFloat=layout.short ? 65:layout.compact ? 71:layout.roomy ? 101:82
        let recovery=hud.dash[chosen]
        let title=hud.operations[chosen]
        return HStack(spacing:6) {
            VStack(spacing:layout.compact ? 2:6) {
                Button {d.action(.dash)} label: {
                    ActionKey(diameter:small,symbol:"bolt.fill",line:"Dash",large:false)
                        .overlay {
                            if recovery>0 {
                                Circle().trim(from:0,to:CGFloat(recovery)/CGFloat(Shift.dashDelay))
                                    .stroke(Color.cherry,lineWidth:4)
                                    .rotationEffect(.degrees(-90))
                            }
                        }
                }.buttonStyle(SweetPress())
                    .opacity(title=="Wait" ? 0.64:1)
                    .disabled(recovery>0 || title=="Wait")
                    .accessibilityLabel("Dash")
                    .accessibilityHint(title=="Wait" ? "Finish cooking or walk away to dash.":"Speed up while walking.")
                    .accessibilityIdentifier("rush.dash")
                Button {d.action(.pass)} label: {
                    ActionKey(diameter:small,symbol:"paperplane.fill",line:"Pass",large:false)
                }.buttonStyle(SweetPress())
                    .accessibilityLabel("Pass to \(hud.chefs[1-chosen])")
                    .accessibilityIdentifier("rush.pass")
            }
            Button {d.action(.use)} label: {
                ActionKey(diameter:large,symbol:operationIcon(title),line:title,large:true)
            }.buttonStyle(SweetPress())
                .disabled(title=="Busy" || title=="Wait")
                .accessibilityLabel(title)
                .accessibilityHint(title=="Busy" ? "The other chef is working here":"Use a nearby station")
                .accessibilityIdentifier("rush.use")
        }
    }

    private func operationIcon(_ operation:String) -> String {
        switch operation {
        case "Serve": "bell.fill"
        case "Wait","Busy": "hourglass"
        case "Clear": "leaf.fill"
        case "Send": "paperplane.fill"
        case "Bake","Simmer": "flame.fill"
        case "Chop": "carrot.fill"
        case "Whisk","Blend": "tornado"
        default: "hand.tap.fill"
        }
    }
}

private struct ServiceLane:View {
    let d:RushDirector
    let layout:ServiceLayout

    var body:some View {
        let hud=d.hud
        let i=hud.chosen
        let tall=layout.compact ? CGFloat(43):50
        let hint=hintText(hud)
        let canFollow=canAct(hud)
        let held=hud.items[i]?.title ?? "Empty hands"
        let name=hud.chefs[i]
        let intro=hud.intro && canFollow
        HStack(spacing:6) {
            HStack(spacing:4) {
                Painting(i==0 ? "friend0":"friend4",tall-1)
                    .padding(.leading,3)
                VStack(alignment:.leading,spacing:-1) {
                    Text(name).font(.bun(layout.short ? 14:17,.black))
                    Text(held).foregroundStyle(Color.caramel)
                        .font(.bun(layout.short ? 12:13,.heavy))
                }
                .frame(maxWidth:.infinity,alignment:.leading)
                .padding(.trailing,3)
            }
            .frame(width:min(158,layout.width*0.359),height:tall)
            .enamel(i==0 ? .vanilla:.butter,radius:23,depth:2)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("Playing as \(name)")
            .accessibilityValue(held)
            .accessibilityAction(named:"Clear planned route") {d.action(.cancel)}
            .accessibilityIdentifier("rush.hand")
            Button(action:didPress) {
                HStack(spacing:6) {
                    if hud.route>0 {
                        Text("+\(hud.route)").font(.bun(13,.heavy))
                            .foregroundStyle(Color.cocoa)
                            .frame(width:26,height:26)
                            .background(Color.honey,in:Circle())
                    }
                    Text(hint).font(.bun(layout.compact ? 16:18,.black))
                    if canFollow {
                        Image(systemName:intro ? "hand.tap.fill":"chevron.right.circle.fill")
                            .font(.bun(layout.compact ? 18:22,.heavy))
                    } else if !d.guidance {
                        Image(systemName:d.team == nil ? "book.fill":"bubble.left.fill").font(.bun(16,.bold))
                    }
                }
                .padding(.horizontal,10)
                .frame(maxWidth:.infinity,minHeight:tall)
                .foregroundStyle(canFollow ? Color.white:Color.cocoa)
                .enamel(canFollow ? .mintLeaf:.vanilla,radius:23,depth:2)
                .contentShape(Rectangle())
                .transaction { $0.animation=nil }
            }.buttonStyle(SweetPress())
                .disabled(!canFollow && d.guidance)
                .accessibilityLabel(hint)
                .accessibilityIdentifier("rush.hint")
        }
        .lineLimit(1).minimumScaleFactor(0.65)
        .padding(.horizontal,layout.compact ? 9:14)
    }

    private func didPress() {
        if d.guidance {d.nudge()}
        else if d.team == nil {d.showRecipes()}
        else {d.signalsOpen.toggle()}
    }

    private func canAct(_ hud:ServiceHUD) -> Bool {
        guard d.guidance else {return false}
        switch hud.hint.task {
        case .use:return true
        case .change:return d.team?.canSignal ?? true
        case .wait,.moving,.rest:return false
        }
    }
    private func hintText(_ hud:ServiceHUD) -> String {
        if !d.guidance {return d.team == nil ? "Recipes":"Quick signals"}
        if let team=d.team,case .change=hud.hint.task {return "Ask \(team.friend) for help"}
        if hud.intro,case .use=hud.hint.task,let next=hud.next {
            return "Tap the \(next.title.lowercased())"
        }
        return hud.hint.text
    }
}

private struct ActionKey:View {
    let diameter:CGFloat
    let symbol:String
    let line:String
    let large:Bool
    var body:some View {
        let base:Color=large ? .mintLeaf:.vanilla
        let top=large ? Color(red:0.012,green:0.524,blue:0.395):.white
        let low=large ? Color(red:0.018,green:0.363,blue:0.284):Color.butter
        ZStack {
            Circle().fill(base)
                .overlay(Circle().stroke(Color.cocoa,lineWidth:2.6))
                .offset(y:large ? 5:2)
            Circle().fill(LinearGradient(colors:[top,low],startPoint:.top,endPoint:.bottom))
                .overlay(Circle().strokeBorder(Color.vanilla,lineWidth:large ? 3:1.8))
                .overlay(Circle().stroke(Color.cocoa,lineWidth:large ? 2.6:2.2))
                .overlay { if large {
                    Circle().inset(by:5)
                        .trim(from:0.584,to:0.827)
                        .stroke(Color.white.opacity(0.42),style:StrokeStyle(lineWidth:1.8,lineCap:.round))
                } }
            VStack(spacing:large ? 0:1) {
                Image(systemName:symbol).font(.bun(diameter*(large ? 0.338:0.347),.heavy))
                Text(line).font(.bun(diameter*(large ? 0.227:0.237),.black))
                    .lineLimit(1).minimumScaleFactor(0.65)
            }
            .foregroundStyle(large ? Color.white:Color.cocoa)
            .shadow(color:large ? Color.cocoa.opacity(0.35):.clear,radius:0,y:1.25)
            .padding(.horizontal,large ? 6:2)
        }
        .frame(width:diameter,height:diameter)
        .shadow(color:.cocoa.opacity(0.17),radius:3,y:4)
        .contentShape(.circle)
    }
}

private struct KitchenWheel:View {
    let size:CGFloat
    let cook:Int
    let move:(TilePoint)->Void
    @Environment(\.quietGame) private var quiet
    @GestureState private var tracking=false
    @State private var offset=CGSize.zero

    var body:some View {
        ZStack {
            Circle().fill(Color(red:0.075,green:0.216,blue:0.263).opacity(0.55))
                .overlay(Circle().stroke(Color.white.opacity(0.94),lineWidth:3.5))
                .overlay(Circle().inset(by:5).stroke(Color.black.opacity(0.11),lineWidth:4))
            ForEach(0..<4,id:\.self) { i in
                Path { p in
                    p.move(to:CGPoint(x:0,y:size*0.079))
                    p.addLine(to:CGPoint(x:size*0.064,y:size*0.016))
                    p.addLine(to:CGPoint(x:size*0.128,y:size*0.079))
                }
                    .stroke(.white,style:StrokeStyle(lineWidth:size*0.034,lineCap:.round,lineJoin:.round))
                    .frame(width:size*0.128,height:size*0.095)
                    .offset(y:-size*0.377)
                    .rotationEffect(.degrees(Double(i)*90))
            }
            Circle()
                .fill(LinearGradient(colors:[Color.white,Color.butter],startPoint:.top,endPoint:.bottom))
                .overlay(Circle().stroke(Color.cocoa,lineWidth:2.6))
                .overlay(Circle().inset(by:4).stroke(Color.white.opacity(0.88),lineWidth:2))
                .frame(width:size*0.53,height:size*0.53)
                .shadow(color:.black.opacity(0.26),radius:1,y:4)
                .offset(offset)
        }
        .frame(width:size,height:size).contentShape(.rect)
        .gesture(DragGesture(minimumDistance:0,coordinateSpace:.local)
            .updating($tracking) { _,active,_ in active=true }
            .onChanged { value in
                let x=value.location.x-size/2
                let y=value.location.y-size/2
                let distance=max(hypot(x,y),size*0.295)
                let dx=x/distance
                let dy=y/distance
                offset=CGSize(width:dx*size*0.265,height:dy*size*0.265)
                move(TilePoint(Float(dx),Float(dy)))
            }
            .onEnded { _ in stop() })
        .onChange(of:tracking) { _,pressed in if !pressed {stop()} }
        .onChange(of:cook) { _,_ in stop() }
        .onDisappear(perform:stop)
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("Movement stick")
        .accessibilityHint("Drag to walk. You can also tap stations to walk to them.")
        .accessibilityIdentifier("rush.stick")
    }

    private func stop() {
        move(.zero)
        withAnimation(quiet ? nil:.spring(duration:0.174,bounce:0.24)) {offset = .zero}
    }
}
