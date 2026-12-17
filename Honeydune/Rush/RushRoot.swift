import SwiftUI

struct RushRoot: View {
    let desk: Counter
    @Environment(\.scenePhase) private var phase
    @Environment(\.quietGame) private var quiet
    @State private var renderingIssue: String?

    var body: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top
            let width = geo.size.width
            let height = geo.size.height + top + geo.safeAreaInsets.bottom
            let compact = height < 736
            let roomy = width>=700 && height>=860
            let kitchenChapter=(desk.game.career.latest-1)/6
            let district=District(rawValue:max(desk.game.branches-1,kitchenChapter)) ?? .palm
            let playTitle = desk.savedShift != nil ? "Resume solo" : TeamLobby.available ? "Play solo" : "Play"
            let logoWidth = min(width * 0.961, height * 0.455)
            let playY = min(geo.size.height - (compact ? 120 : 134),height*0.789-top)
            ZStack {
                if let renderingIssue {
                    Image(decorative:"lagoon").resizable().scaledToFill().ignoresSafeArea()
                    VStack {
                        Painting("friend0",120)
                        Text(renderingIssue).font(.headline)
                        WarmButton(title:"Open my bakery",art:"shop") { desk.go(.bakery) }
                    }.foregroundStyle(Color.cocoa)
                    .padding().enamel().padding()
                } else {
                    KitchenStage(active: phase == .active && desk.page == nil,rate:30,gentle:quiet,still:quiet) { message in
                        renderingIssue = message
                    } draw: { clay, frame in
                        let t: Float = frame.gentle ? 0.15 : frame.time
                        Marina.set(&clay, time:t, gentle:frame.gentle,district:district)
                        return (Marina.portrait(aspect:frame.aspect,time:t,gentle:frame.gentle),
                                StageLighting(time:t,night:MarketScene(place:district).sunset,mist:1))
                    }
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
                    Image(decorative:"honeyRush").resizable().interpolation(.high).scaledToFit()
                        .frame(width:logoWidth)
                        .shadow(color:.cocoa.opacity(0.23),radius:5,y:7)
                        .position(x:width*0.50,y:max(55+logoWidth*0.242,height*0.21-top))
                        .accessibilityHidden(true)
                    HStack {
                        Button { desk.open(.noAds) } label: {
                            HStack(spacing:6) {
                                Image(systemName: desk.adFree ? "checkmark.seal.fill":"rectangle.slash.fill")
                                    .font(.bun(16,.heavy))
                                Text(desk.adFree ? "Ad-free":"Remove Ads").font(.bun(15,.black))
                            }
                            .foregroundStyle(Color.cocoa)
                            .padding(.horizontal,13).frame(minHeight:41)
                            .enamel(.vanilla,radius:21,depth:2)
                            .frame(minHeight:47).contentShape(.rect)
                        }
                        .buttonStyle(Press()).accessibilityIdentifier("store.fromHome")
                        Spacer()
                        Ornament(symbol:"gearshape.fill",label:"Settings") { desk.open(.settings) }
                            .accessibilityIdentifier("home.settings")
                    }
                    .frame(width:width-34)
                    .position(x:width/2,y:29)
                    VStack(spacing:compact ? 15:19) {
                        Button {
                            desk.go(.kitchen)
                        } label: {
                            HStack(spacing:13) {
                                Image(systemName:"play.fill")
                                    .font(.bun(compact ? 23:26,.black))
                                Text(playTitle)
                                    .font(.bun(desk.savedShift != nil ? (compact ? 27:30):(compact ? 30:34),.black))
                                    .lineLimit(1).minimumScaleFactor(0.70)
                            }
                            .foregroundStyle(.white).shadow(color:Color(red:0.03,green:0.31,blue:0.263),radius:0,y:2)
                            .frame(width:min(272,width*0.643),height:compact ? 64:74)
                            .modifier(SweetButton())
                        }.buttonStyle(SweetPress())
                        .accessibilityLabel(playTitle)
                        .accessibilityValue(desk.savedShift?.level.map {ServiceBook.kitchen($0).title} ?? "")
                        .accessibilityIdentifier("rush.play")
                        HStack(spacing:14) {
                            if TeamLobby.available {
                                Button { desk.go(.kitchen,online:true) } label: {
                                    HStack(spacing:6) {
                                        Image(systemName:"globe.americas.fill")
                                            .font(.bun(compact ? 26:30,.black))
                                            .foregroundStyle(Color.mintLeaf,Color.lagoon)
                                        Text(desk.lobby.invited ? "Invite!":"Online")
                                    }
                                    .frame(width:min(145,width*0.369),height:compact ? 50:55)
                                    .modifier(SweetButton(green:false,curve:24))
                                    .overlay(alignment:.topTrailing) {
                                        if desk.lobby.invited {
                                            Image(systemName:"envelope.fill")
                                                .font(.bun(14,.heavy)).foregroundStyle(Color.white)
                                                .padding(5).background(Color.cherry,in:Circle())
                                                .offset(x:4,y:-5)
                                        }
                                    }
                                }
                                .buttonStyle(SweetPress()).accessibilityIdentifier("home.online")
                                .accessibilityLabel(desk.lobby.invited ? "Online, new invitation":"Play online")
                            }
                            Button { desk.go(.bakery) } label: {
                                HStack(spacing:5) {
                                    Painting("shop",compact ? 33:37)
                                    Text("My bakery")
                                }
                                .padding(.horizontal,8)
                                .frame(width:min(184,width*(TeamLobby.available ? 0.458:0.59)),height:compact ? 50:55)
                                .modifier(SweetButton(green:false,curve:24))
                            }
                            .buttonStyle(SweetPress()).accessibilityIdentifier("home.bakery")
                        }
                        .font(.bun(compact ? 19:21,.black)).lineLimit(1).minimumScaleFactor(0.76)
                        .foregroundStyle(Color.cocoa)
                    }
                    .scaleEffect(roomy ? 1.18:1)
                    .position(x:width/2,y:playY+(compact ? 31:36))
                }
            }
            .frame(width:width,height:geo.size.height)
        }
        .background(Color(red:0.24,green:0.73,blue:0.86).ignoresSafeArea())
        .accessibilityElement(children:.contain)
        .accessibilityLabel("Honeydune Rush")
    }
}

struct SweetButton: ViewModifier {
    var green = true
    var curve: CGFloat = 28
    var depth: CGFloat = 5
    func body(content:Content) -> some View {
        let shape=RoundedRectangle(cornerRadius:curve,style:.continuous)
        let a=green ? Color(red:0.114,green:0.783,blue:0.581) : .white
        let b=green ? Color(red:0.004,green:0.434,blue:0.344) : Color(red:1,green:0.835,blue:0.482)
        let c=green ? Color(red:0.018,green:0.301,blue:0.246) : Color(red:0.843,green:0.433,blue:0.134)
        let glaze=green ? Gradient(stops:[
            .init(color:a,location:0.03),
            .init(color:Color(red:0.007,green:0.493,blue:0.373),location:0.32),
            .init(color:b,location:0.84),
            .init(color:Color(red:0.04,green:0.576,blue:0.386),location:1)
        ]):Gradient(colors:[a,b])
        let outline=Color(red:0.299,green:0.129,blue:0.136)
        content.background {
            ZStack {
                shape.fill(c).overlay(shape.stroke(outline,lineWidth:3)).offset(y:depth)
                shape.fill(LinearGradient(gradient:glaze,startPoint:.top,endPoint:.bottom))
                    .overlay(shape.strokeBorder(Color.vanilla,lineWidth:2.3))
                    .overlay(shape.stroke(outline,lineWidth:3))
                shape.inset(by:5)
                    .stroke(LinearGradient(colors:[.white.opacity(0.69),.white.opacity(0.02),.clear],
                                           startPoint:.top,endPoint:.bottom),lineWidth:2.3)
                HStack(spacing:4) {
                    Capsule().fill(.white.opacity(0.83)).frame(width:12,height:4).rotationEffect(.degrees(-24))
                    Circle().fill(.white.opacity(0.75)).frame(width:4,height:4).offset(y:-2)
                }
                .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
                .padding(.leading,16).padding(.top,11)
                .allowsHitTesting(false)
            }
            .shadow(color:Color.cocoa.opacity(0.20),radius:4,y:5)
        }
        .contentShape(shape)
    }
}

struct SweetPress: ButtonStyle {
    @Environment(\.quietGame) private var quiet
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? -0.055:0)
            .scaleEffect(configuration.isPressed && !quiet ? 0.954:1)
            .offset(y:configuration.isPressed && !quiet ? 3:0)
            .animation(quiet ? nil:.spring(duration:0.153,bounce:0.19),value:configuration.isPressed)
    }
}

