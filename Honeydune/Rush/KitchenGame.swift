import SwiftUI

/// Keep the 3D stage and its touch targets in the same coordinate space.
/// The camera uses the whole screen. Interactive chrome stays in the safe area.
struct ServiceLayout {
    let size: CGSize
    let top: CGFloat
    let bottom: CGFloat
    let safeHeight: CGFloat
    let compact: Bool
    let short: Bool
    let center: Float
    let scale: Float
    let camera: WorldCamera
    let unit: CGFloat

    var width: CGFloat { size.width }
    var height: CGFloat { size.height }
    var roomy: Bool { width>=640 && safeHeight>=720 }
    var rowHeight: CGFloat { compact ? 48:roomy ? 66:54 }
    var ticketHeight: CGFloat { short ? 55:compact ? 65:roomy ? 90:75 }
    var wheelSize: CGFloat { short ? 76:compact ? 90:roomy ? 133:106 }
    var dockHeight: CGFloat { wheelSize + (compact ? 53:roomy ? 92:68) }

    init(size safe:CGSize, insets:EdgeInsets) {
        top=insets.top
        bottom=insets.bottom
        safeHeight=max(1,safe.height)
        let h=max(1,safe.height+insets.top+insets.bottom)
        let w=max(1,safe.width)
        size=CGSize(width:w,height:h)
        compact=safe.height<730 || w<365
        short=safe.height<618
        let expansive=w>=640 && safe.height>=720
        let near:CGFloat=short ? 109:compact ? 118:expansive ? 167:139
        let far:CGFloat=short ? 131:compact ? 147:expansive ? 230:178
        let playHeight=max(110,safe.height-near-far)
        let ratio=Float(h/w)
        let idealWidth=w*(ratio<1.92 ? 1.03:1.075)
        let focusY=top+near+playHeight/2
        center=Float(1-focusY/h)
        scale=max(0.1,min(1.025,Float(playHeight/idealWidth)))
        let lens=KitchenFloor.camera(ratio,center:center,scale:scale)
        camera=lens
        unit=w/CGFloat(lens.width)
    }

    /// The world and the controls use the same camera. Reserve room for
    /// a chef’s head even when the station is on the edge of the board.
    func head(_ spot:TilePoint) -> CGPoint {
        project(KitchenFloor.place(spot,0.73).origin)
    }

    func stationLabel(center:CGPoint, tall:Bool, chefs:[CGPoint]) -> (point:CGPoint, below:Bool)? {
        let x=max(44,min(width-44,center.x))
        let y=center.y-unit*(tall ? 0.958:0.79)
        for below in [false,true] {
            let target=CGPoint(x:x,y:below ? center.y+unit*0.83:y)
            guard target.y>=rowHeight+ticketHeight+18,
                  target.y<=safeHeight-dockHeight-18 else {continue}
            guard !chefs.contains(where:{
                abs($0.x-target.x)<unit*0.35+37 && abs($0.y-target.y)<unit*0.36+15
            }) else {continue}
            return (target,below)
        }
        return nil
    }

    func noticeY(chefs:[CGPoint],focus:CGPoint?) -> CGFloat {
        let margin=max(unit*0.66,29)
        let low=safeHeight-dockHeight-margin
        let high=rowHeight+ticketHeight+margin
        let clearance=margin+unit*0.52
        let nearChef=chefs.contains {abs($0.y-low)<clearance}
        let nearStation=focus.map {abs($0.y-low)<clearance} ?? false
        if (nearChef || nearStation) && !chefs.contains(where:{abs($0.y-high)<clearance}) &&
            (focus.map {abs($0.y-high)>=clearance} ?? true) {return high}
        return low
    }

    func project(_ world:V3) -> CGPoint {
        let projected=camera.project(world)
        return CGPoint(x:CGFloat(projected.x)*width,y:CGFloat(projected.y)*height-top)
    }
}

struct KitchenGame: View {
    let desk:Counter
    @State private var director:RushDirector?

    var body:some View {
        ZStack {
            Color(red:0.15,green:0.70,blue:0.82).ignoresSafeArea()
            if let d=director { ServiceStage(d:d) }
        }
        .onAppear {
            if director == nil {
                let play=RushDirector(desk)
                desk.lanternShift=play.kitchen.night
                director=play
            }
        }
    }
}

private struct ServiceStage: View {
    let d:RushDirector
    @Environment(\.scenePhase) private var phase
    @Environment(\.quietGame) private var quiet
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl

    var active:Bool { phase == .active && d.desk.diskStatus == .clean && d.desk.page==nil && !d.desk.ads.takingOver && d.launchError==nil }
    var body:some View {
        GeometryReader { geo in
            let layout=ServiceLayout(size:geo.size,insets:geo.safeAreaInsets)
            ZStack {
                KitchenStage(active:active,rate:d.playing ? 60:30,gentle:quiet,
                             still:!d.playing && (quiet || !d.ready)) { failure in
                    d.pause()
                    d.launchError=failure
                } draw: { world,frame in
                    d.render(&world,frame:frame,center:layout.center,scale:layout.scale)
                }
                .ignoresSafeArea(edges:.vertical)
                .accessibilityHidden(true)
                if let failure=d.launchError {
                    VStack(spacing:18) {
                        Painting("friend0",94)
                        Text("The kitchen couldn’t open").font(.bun(22,.black))
                        Text(failure).font(.callout).multilineTextAlignment(.center)
                        WarmButton(title:"Main menu",art:"shop",action:d.leave)
                    }.padding(22).enamel().padding()
                } else {
                    if !d.playing && !d.ready && (d.page != .pairing || d.team?.phase == .joining) {
                        Color(red:0.12,green:0.07,blue:0.16).opacity(0.49)
                            .ignoresSafeArea().accessibilityHidden(true)
                    }
                    switch d.page {
                    case .ready: KitchenBrief(d:d,layout:layout).frame(maxWidth:644)
                    case .run: ServiceControls(d:d,layout:layout)
                    case .pause: ServicePause(d:d,layout:layout)
                    case .map: KitchenList(d:d,layout:layout)
                    case .recipeBook: RecipeFile(d:d,layout:layout)
                    case .result: KitchenResult(d:d,layout:layout)
                    case .lobby: OnlineMenu(d:d,layout:layout)
                    case .pairing: PairBrief(d:d,layout:layout).frame(maxWidth:644)
                    case .teamWait: PairTimer(d:d,layout:layout)
                    case .lost: PairClosed(d:d,layout:layout)
                    }
                }
            }
            .frame(width:layout.width,height:layout.safeHeight)
            .foregroundStyle(Color.cocoa)
            .allowsHitTesting(active || d.launchError != nil)
        }
        .alert("Couldn’t reopen the shift",isPresented:Binding(get:{d.lostBookmark},set:{
            if !$0 {d.dismissLostBookmark()}
        })) {
            Button("Got it",role:.cancel) {}
        } message:{
            Text("Your bakery, stars and tips are safe. You can start a new shift here.")
        }
        .onChange(of:active) { _,running in
            if !running { d.pause() }
        }
        .onChange(of:d.desk.diskStatus) { _,status in
            if status == .clean { d.recoverResult() }
        }
        .onChange(of:voiceOver) { _,enabled in if enabled { d.pause() } }
        .onChange(of:switchControl) { _,enabled in if enabled { d.pause() } }
        .onChange(of:quiet) { _,enabled in d.gentle=enabled }
        .onChange(of:d.desk.lobby.connectionID,initial:true) { _,_ in d.attachIfMatched() }
        .onChange(of:d.page) { _,page in
            if !active && (page == .run || page == .teamWait) {d.pause()}
        }
        .task(id:d.linkID) {
            if let id=d.linkID {await d.runOnline(id:id)}
        }
        .onDisappear {
            if d.desk.area != .kitchen { d.stopMatching() }
            else { d.pause() }
        }
        .accessibilityElement(children:.contain)
        .accessibilityLabel(d.team == nil ? "Honeydune Rush":"Team kitchen")
        .accessibilityAction(.escape) {
            switch d.page {
            case .map,.recipeBook:d.closeDetail()
            case .run: if d.signalsOpen {d.signalsOpen=false} else {d.pause()}
            case .pause:d.resume()
            case .ready,.result,.lobby,.lost,.pairing:d.leave()
            case .teamWait:if d.team?.takingBreak==true {d.resume()}
            }
        }
    }
}

struct ServiceControls: View {
    let d:RushDirector
    let layout:ServiceLayout
    @Environment(\.quietGame) private var quiet

    var body:some View {
        ZStack {
            Color.clear.frame(width:layout.width,height:layout.height)
                .contentShape(.rect)
                .gesture(SpatialTapGesture().onEnded { tap in
                    d.touch(tap.location,size:layout.size,camera:layout.camera)
                })
                .position(x:layout.width/2,y:layout.height/2-layout.top)
                .accessibilityHidden(true)
            ServiceWorktops(d:d,layout:layout)
            VStack(spacing:0) {
                TicketRack(d:d,layout:layout).padding(.top,layout.roomy ? 12:0)
                Spacer(minLength:0)
                ChefControls(d:d,layout:layout).padding(.bottom,layout.roomy ? 5:0)
            }
            NoticeLayer(d:d,layout:layout)
                .allowsHitTesting(false)
            if let team=d.team, d.signalsOpen {
                TeamSignals(d:d,team:team,layout:layout)
                    .transition(quiet ? .identity:.opacity)
            }
        }.frame(width:layout.width,height:layout.safeHeight)
            .onDisappear {
                if d.playing { d.action(.stick(.zero)) }
            }
    }
}

private struct ServiceWorktops:View {
    let d:RushDirector
    let layout:ServiceLayout

    var body:some View {
        let hud=d.hud
        let unit=layout.unit
        let height=max(40,unit*0.834)
        let heads=hud.spot.map(layout.head)
        ForEach(hud.markers) { station in
            let center=layout.project(station.center)
            let pointer=d.guidance && station.id==hud.hint.tile
            let label=station.hot ? "Hot" : station.ready ? "Ready" : station.title
            Button { d.action(.station(station.id)) } label: {
                Color.clear
                    .frame(width:max(44,unit*0.984),height:height)
                    .contentShape(.rect)
            }.buttonStyle(.plain)
                .accessibilityLabel(station.title)
                .accessibilityHint("Walk here and use this station")
                .accessibilityValue(station.subtext)
                .accessibilityIdentifier("station.\(station.id)")
                .position(center)
            if pointer || station.hot {
                if let tag=layout.stationLabel(center:center,tall:station.tall,chefs:heads) {
                    StationTag(text:label,hot:station.hot,below:tag.below)
                        .frame(width:96)
                        .position(tag.point)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                } else {
                    Image(systemName:station.hot ? "flame.fill":"chevron.down")
                        .font(.bun(14,.black)).foregroundStyle(.white)
                        .frame(width:23,height:23)
                        .background(station.hot ? Color.cherry:Color.cocoa,in:Circle())
                        .position(x:center.x,y:center.y-unit*0.36)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
    }
}

private struct StationTag: View {
    let text:String
    let hot:Bool
    let below:Bool

    var body:some View {
        let ink:Color=hot ? .cherry:.cocoa
        VStack(spacing:-3) {
            if below { triangle(ink).rotationEffect(.degrees(180)) }
            Text(text).font(.bun(14,.heavy)).lineLimit(1).minimumScaleFactor(0.77)
                .foregroundStyle(.white)
                .padding(.horizontal,10).padding(.vertical,4)
                .background(ink,in:Capsule())
            if !below {triangle(ink)}
        }
        .shadow(color:.cocoa.opacity(0.24),radius:2,y:2)
    }
    private func triangle(_ ink:Color) -> some View {
        TrianglePoint().fill(ink).frame(width:14,height:9)
    }
}

struct TrianglePoint:Shape {
    func path(in rect:CGRect)->Path {
        var p=Path()
        p.move(to:CGPoint(x:rect.minX,y:rect.minY))
        p.addLine(to:CGPoint(x:rect.maxX,y:rect.minY))
        p.addLine(to:CGPoint(x:rect.midX,y:rect.maxY))
        p.closeSubpath()
        return p
    }
}

private struct NoticeLayer:View {
    let d:RushDirector
    let layout:ServiceLayout
    @Environment(\.quietGame) private var quiet

    var body:some View {
        let hud=d.hud
        let signal=d.team?.signal
        let words=signal.map{"\(d.team?.friend ?? "Partner") · \(TeamDisplay.signals[$0])"}
        let network=d.team?.slow==true ? "Waiting for connection":nil
        let delivered=hud.delivered != nil && hud.message==nil && hud.warning==nil && words==nil && network==nil
        let message=network ?? words ?? hud.message ?? hud.warning ?? hud.delivered
        let focus=d.guidance ? hud.markers.first(where:{$0.id==hud.hint.tile}).map{layout.project($0.center)}:nil
        VStack(spacing:0) {
            if let message {
                HStack(spacing:7) {
                    if delivered { Painting("star",25) }
                    if network != nil {Image(systemName:"wifi.exclamationmark").foregroundStyle(Color.honey)}
                    else if let signal {Image(systemName:TeamDisplay.icons[signal]).foregroundStyle(Color.honey)}
                    else if hud.warning != nil {Image(systemName:"exclamationmark.triangle.fill").foregroundStyle(Color.honey)}
                    Text(message)
                        .font(.bun(delivered ? 22:16,.heavy))
                        .lineLimit(2).minimumScaleFactor(0.82)
                        .multilineTextAlignment(.center)
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal,15).padding(.vertical,7)
                .background((delivered ? Color.mintLeaf:Color.cocoa).opacity(0.97),in:Capsule())
                .overlay(Capsule().stroke(.white.opacity(0.82),lineWidth:2))
                .shadow(color:.black.opacity(0.24),radius:3,y:3)
                .accessibilityIdentifier("rush.notice")
                .transition(quiet ? .identity:.scale(scale:0.91).combined(with:.opacity))
            }
        }
        .frame(width:max(150,layout.width-26))
        .position(x:layout.width/2,y:layout.noticeY(chefs:hud.spot.map(layout.head),focus:focus))
        .animation(quiet ? nil:.spring(duration:0.20,bounce:0.27),value:message)
    }
}

