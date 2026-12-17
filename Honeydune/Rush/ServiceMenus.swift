import SwiftUI

struct ServiceButton:View {
    let text:String
    let symbol:String
    var primary=true
    var height:CGFloat=54
    let action:()->Void
    var body:some View {
        Button(action:action) {
            HStack(spacing:9) {
                if !symbol.isEmpty {
                    Image(systemName:symbol).font(.bun(height*0.322,.black))
                }
                Text(text).font(.bun(height*0.4,.black))
            }
            .lineLimit(1).minimumScaleFactor(0.72)
            .foregroundStyle(primary ? Color.white:Color.cocoa)
            .shadow(color:primary ? Color.mintLeaf.opacity(0.69):.clear,radius:0,y:1.6)
            .padding(.horizontal,14)
            .frame(maxWidth:.infinity,minHeight:height)
            .modifier(SweetButton(green:primary,curve:min(27,height/2),depth:height>49 ? 5:3))
        }
        .buttonStyle(SweetPress())
        .accessibilityLabel(text)
    }
}

struct StarLine:View {
    let count:Int
    let size:CGFloat
    var arched=false
    @Environment(\.quietGame) private var quiet
    @State private var shown=false

    var body:some View {
        HStack(spacing:arched ? -size*0.035:0) {
            ForEach(0..<3,id:\.self) { i in
                let earned=i<count
                Painting("star",arched && i==1 ? size*1.17:size)
                    .saturation(earned ? 1:0)
                    .brightness(earned ? 0:-0.08)
                    .opacity(earned ? 1:0.43)
                    .rotationEffect(.degrees(arched ? Double(i-1)*13:0))
                    .scaleEffect(arched && !quiet && !shown && earned ? 0.13:1)
                    .offset(y:arched && i==1 ? -size*0.12:0)
                    .animation(arched && !quiet ? .spring(duration:0.51,bounce:0.56).delay(0.08+Double(i)*0.165):nil,value:shown)
            }
        }.accessibilityElement(children:.ignore).accessibilityLabel("\(count) of 3 stars")
            .onAppear {shown=true}
    }
}

struct KitchenBrief:View {
    let d:RushDirector
    let layout:ServiceLayout

    var body:some View {
        let k=d.kitchen
        let daily=d.style == .daily
        let previous=daily ? 0:d.desk.game.career.record(k.id).stars
        let h:CGFloat=layout.compact ? 51:61
        let title=daily ? "Daily rush":k.district.name.english+"   "+k.arc
        VStack(spacing:layout.compact ? 10:14) {
            HStack(spacing:10) {
                Ornament(symbol:"house.fill",label:"Main menu",action:d.leave)
                    .accessibilityIdentifier("kitchen.home")
                VStack(spacing:0) {
                    Text(title.uppercased()).font(.bun(layout.compact ? 13:15,.black)).tracking(0.5)
                        .foregroundStyle(Color.caramel)
                    Text(k.title).font(.bun(layout.compact ? 24:28,.black))
                }
                .lineLimit(1).minimumScaleFactor(0.67)
                .padding(.vertical,layout.compact ? 5:8).padding(.horizontal,9)
                .frame(maxWidth:.infinity)
                .enamel(.vanilla,radius:24)
                .accessibilityElement(children:.combine)
                .accessibilityIdentifier("kitchen.title")
                Ornament(symbol:"map.fill",label:"All kitchens",action:d.showMap)
                    .accessibilityIdentifier("kitchen.map")
            }
            HStack(spacing:9) {
                Image(systemName:"timer").foregroundStyle(Color.cherry)
                Text(timeLabel(k.seconds)).monospacedDigit()
                Rectangle().fill(Color.crust.opacity(0.28)).frame(width:2,height:18)
                if previous==0 {
                    Painting("star",layout.compact ? 25:29)
                    Text("Serve \(k.goal) orders")
                } else {
                    StarLine(count:previous,size:layout.compact ? 19:22)
                    if previous==3 {Text("All stars earned")}
                    else {Text("Serve \(k.goals[previous]) for \(previous+1) stars")}
                }
            }
            .font(.bun(layout.compact ? 16:18,.heavy))
            .lineLimit(1).minimumScaleFactor(0.75)
            .padding(.horizontal,15)
            .frame(height:layout.compact ? 35:40)
            .enamel(.butter,radius:21,depth:2)
            .accessibilityElement(children:.combine)
            Spacer(minLength:0)
            HStack(spacing:8) {
                Painting(k.menu[0].art,layout.compact ? 48:59)
                Text(k.note)
                    .font(.bun(layout.compact ? 15:17,.bold))
                    .lineLimit(3).minimumScaleFactor(0.78)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth:.infinity,alignment:.leading)
            }
            .padding(.horizontal,13)
            .padding(.vertical,layout.compact ? 7:9)
            .enamel(.vanilla,radius:23,depth:3)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel(k.note)
            HStack(spacing:layout.compact ? 9:13) {
                menuChip("journal","Recipes",layout.compact,d.showRecipes)
                    .accessibilityIdentifier("kitchen.recipes")
                ServiceButton(text:daily ? "Start daily":"Start shift",symbol:"play.fill",height:h) {
                    d.start()
                }.accessibilityIdentifier("kitchen.start")
                if daily {
                    menuChip("map","Story",layout.compact) {d.change(to:d.latest)}
                        .accessibilityIdentifier("kitchen.story")
                } else {
                    menuChip("toque","Practice",layout.compact) {
                        d.style = .practice
                        d.start()
                    }
                    .accessibilityHint("No time limit, stars or tips")
                    .accessibilityIdentifier("kitchen.practice")
                }
            }
        }
        .padding(.horizontal,layout.compact ? 11:15)
        .padding(.top,layout.compact ? 5:8)
        .padding(.bottom,layout.compact ? 10:13)
    }

    private func menuChip(_ art:String,_ name:String,_ compact:Bool,_ go:@escaping ()->Void) -> some View {
        Button(action:go) {
            VStack(spacing:1) {
                Painting(art,compact ? 26:31).accessibilityHidden(true)
                Text(name).font(.bun(compact ? 13:14,.black)).lineLimit(1)
                    .minimumScaleFactor(0.87)
                    .foregroundStyle(Color(red:0.19,green:0.071,blue:0.04))
            }
            .frame(width:compact ? 66:74,height:compact ? 52:61)
            .enamel(.vanilla,radius:19)
        }.buttonStyle(Press())
    }
}

/// A scrollable sheet with natural content height on tall phones.
struct ServicePanel<Content:View>:View {
    let layout:ServiceLayout
    let content:Content

    init(_ layout:ServiceLayout,@ViewBuilder content:()->Content) {
        self.layout=layout
        self.content=content()
    }

    var body:some View {
        ScrollView {
            VStack(spacing:0) {
                content
                    .padding(.horizontal,layout.compact ? 17:20)
                    .padding(.vertical,layout.compact ? 16:23)
                    .frame(maxWidth:430)
                    .enamel(.vanilla,radius:32,depth:6)
                    .background {
                        RoundedRectangle(cornerRadius:32,style:.continuous)
                            .fill(Color.cocoa).shadow(color:.black.opacity(0.18),radius:9,y:9)
                    }
                    .padding(.horizontal,layout.width<354 ? 12:20)
                    .padding(.vertical,16)
            }.frame(maxWidth:.infinity,minHeight:layout.safeHeight)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
    }
}

struct ServicePause:View {
    let d:RushDirector
    let layout:ServiceLayout
    @State private var pending:Choice?
    private enum Choice:Identifiable {
        case restart, leave
        var id:Self {self}
    }
    var body:some View {
        let practice=d.style == .practice
        let score=d.hud.served
        ServicePanel(layout) {
            VStack(spacing:layout.compact ? 12:16) {
                HStack {
                    Painting("toque",51)
                    VStack(alignment:.leading,spacing:1) {
                        Text(d.returning ? "Welcome back":"Paused").font(.bun(d.returning ? 24:30,.black))
                        Text(d.kitchen.title).font(.bun(17,.bold)).foregroundStyle(Color.caramel)
                    }.lineLimit(1).minimumScaleFactor(0.72)
                    Spacer()
                    Ornament(symbol:"gearshape.fill",label:"Settings") { d.desk.open(.settings) }
                        .accessibilityIdentifier("pause.settings")
                }
                HStack {
                    Label(practice ? "Practice":timeLabel(d.hud.remaining),systemImage:practice ? "infinity":"timer")
                    Spacer()
                    Label("\(score) served",systemImage:"bell.fill")
                }.font(.bun(17,.heavy))
                    .padding(12).background(Color.butter,in:RoundedRectangle(cornerRadius:16))
                ServiceButton(text:"Resume",symbol:"play.fill",action:d.resume)
                    .accessibilityIdentifier("pause.resume")
                HStack(spacing:12) {
                    ServiceButton(text:"Recipes",symbol:"book.fill",primary:false,height:46,action:d.showRecipes)
                        .accessibilityIdentifier("pause.recipes")
                    ServiceButton(text:practice ? "Finish":"Restart",
                                  symbol:practice ? "checkmark":"arrow.clockwise",primary:false,height:46) {
                        if practice { d.retire() } else { pending = .restart }
                    }.accessibilityIdentifier("pause.restart")
                }
                VStack(spacing:4) {
                    Toggle("Guide me",isOn:Binding(get:{d.desk.prefs.kitchenGuides != false},
                                                  set:{d.desk.prefs.kitchenGuides=$0}))
                        .accessibilityIdentifier("pause.guide")
                    if d.hud.intro && d.desk.prefs.kitchenGuides == false {
                        Text("The guide stays on through your first bake.")
                            .font(.bun(14,.bold)).foregroundStyle(Color.caramel)
                    }
                    Toggle("Left-handed buttons",isOn:Binding(get:{d.desk.prefs.leftHanded == true},
                                                              set:{d.desk.prefs.leftHanded=$0}))
                        .accessibilityIdentifier("pause.left")
                }
                .toggleStyle(.switch).tint(Color.mintLeaf)
                .font(.bun(17,.heavy)).padding(.top,2)
                if !practice && !d.canKeepShift {
                    Text(d.desk.savedShift == nil
                         ? "The save limit is full. Finish this shift to keep your score."
                         : "The save limit is full. Your earlier save is safe. Finish this shift to keep your score.")
                        .font(.bun(15,.bold)).multilineTextAlignment(.center)
                }
                HStack(spacing:10) {
                    if d.canKeepShift {
                        Button(action:d.saveForLater) {
                            Label("Save & exit",systemImage:"house.fill")
                                .frame(maxWidth:.infinity,minHeight:46)
                                .enamel(.butter,radius:21,depth:2)
                        }
                        .buttonStyle(Press()).accessibilityIdentifier("pause.save")
                    }
                    Button {pending = .leave} label: {
                        Label(d.canKeepShift ? "Quit":"Leave shift",systemImage:d.canKeepShift ? "xmark":"house.fill")
                            .foregroundStyle(Color(red:0.555,green:0.106,blue:0.117))
                            .frame(maxWidth:.infinity,minHeight:46)
                            .contentShape(.rect)
                    }.buttonStyle(Press()).accessibilityIdentifier("pause.leave")
                }.font(.bun(17,.heavy)).lineLimit(1).minimumScaleFactor(0.77)
            }
        }
        .alert(item:$pending) { intent in
            let exiting=intent == .leave
            return Alert(title:Text(exiting ? "Discard this shift?":"Restart this shift?"),
                         message:Text("You’ll lose this round’s progress. Your saved stars and tips are safe."),
                         primaryButton:.cancel(Text("Keep playing")),
                         secondaryButton:.destructive(Text(exiting ? "Leave":"Restart")) {
                if exiting {d.quitShift()} else {d.start()}
            })
        }
    }
}

struct KitchenResult:View {
    let d:RushDirector
    let layout:ServiceLayout

    private var practice:Bool {d.style == .practice}

    var body:some View {
        let hud=d.hud
        let win=hud.success>0
        let step=d.canAdvance
        let title=d.team != nil ? (d.best ? "Team record!":"Team score"):practice ? "Practice complete":win ? (d.settlement != nil ? d.milestone:nil) ?? (d.best ? "New best!":"Shift complete!") : "Time’s up"
        ServicePanel(layout) {
            VStack(spacing:layout.compact ? 11:15) {
                Text(d.style == .daily ? "DAILY RUSH":d.kitchen.title.uppercased())
                    .font(.bun(14,.black)).tracking(1.3).foregroundStyle(Color.caramel)
                if !practice {
                    StarLine(count:hud.success,size:layout.compact ? 55:70,arched:true)
                        .padding(.top,7)
                } else {
                    Painting("happy0",87)
                }
                Text(title).font(.bun(layout.compact ? 27:32,.black))
                    .minimumScaleFactor(0.70).lineLimit(1)
                    .accessibilityIdentifier("result.title")
                if !win && !practice {
                    Text("Serve \(d.kitchen.goal) orders for your first star.")
                        .font(.bun(16,.bold)).foregroundStyle(Color.caramel)
                        .multilineTextAlignment(.center)
                }
                HStack(spacing:4) {
                    summary("Served",hud.served)
                    divider
                    summary("Best chain",hud.bestChain)
                    divider
                    summary("Score",hud.score)
                }.padding(.vertical,10)
                    .background(Color.butter,in:RoundedRectangle(cornerRadius:18))
                if let receipt=d.settlement,receipt.tips>0 {
                    tips(receipt)
                }
                if let notice=d.notice {
                    Text(notice).multilineTextAlignment(.center)
                        .font(.bun(15,.bold)).foregroundStyle(Color.cherry)
                }
                if let team=d.team {
                    TeamEndButtons(d:d,team:team)
                } else {
                    VStack(spacing:8) {
                        if d.endsWithAd {
                            Text("A short ad plays before the next shift.")
                                .foregroundStyle(Color.caramel).font(.bun(15,.bold))
                                .accessibilityIdentifier("result.adNotice")
                        }
                        ServiceButton(text:step ? "Next kitchen":practice ? "Start rush":"Play again",
                                      symbol:step ? "arrow.right":practice ? "play.fill":"arrow.clockwise",
                                      height:layout.compact ? 50:57) {
                            if practice {
                                d.style = .rush
                                d.start()
                            } else {
                                d.next()
                            }
                        }
                        .accessibilityIdentifier("result.next")
                    }
                    HStack(spacing:13) {
                        Ornament(symbol:"house.fill",label:"Main menu",action:d.leave)
                            .accessibilityIdentifier("result.home")
                        Button(action:d.showMap) {
                            Label("Kitchens",systemImage:"map.fill")
                                .font(.bun(17,.heavy)).frame(maxWidth:.infinity,minHeight:46)
                                .enamel(.butter,radius:22)
                        }.buttonStyle(Press()).accessibilityIdentifier("result.map")
                        if step {
                            Ornament(symbol:"arrow.clockwise",label:"Replay") { d.next(replay:true) }
                                .accessibilityIdentifier("result.again")
                        } else {
                            Ornament(symbol:"book.fill",label:"Recipes",action:d.showRecipes)
                                .accessibilityIdentifier("result.recipes")
                        }
                    }.padding(.top,4)
                }
            }
        }.disabled(d.locked)
    }

    private var divider:some View { Rectangle().fill(Color.crust.opacity(0.28)).frame(width:1,height:37) }

    private func summary(_ title:String,_ value:Int)->some View {
        VStack(spacing:1) {
            Text(title).font(.bun(13,.bold)).foregroundStyle(Color.caramel)
            Text(Language.en.number(value)).font(.bun(22,.black)).monospacedDigit()
        }
        .lineLimit(1).minimumScaleFactor(0.73).frame(maxWidth:.infinity)
        .accessibilityElement(children:.combine)
    }

    @ViewBuilder private func tips(_ receipt:KitchenReceipt)->some View {
        let amount=receipt.tips*(d.bonusGranted ? 2:1)
        VStack(spacing:7) {
            HStack(spacing:7) {
                Painting("coin",31)
                Text("+\(amount) for your bakery")
                    .font(.bun(19,.black)).foregroundStyle(Color.mintLeaf)
            }.accessibilityElement(children:.combine).accessibilityIdentifier("result.tips")
            if d.haveBonus && !d.bonusGranted {
                Button(action:d.doubleTips) {
                    HStack(spacing:7) {
                        Image(systemName:d.desk.adFree ? "gift.fill":"play.rectangle.fill")
                        Text(d.desk.adFree ? "Double my tips":"Watch an ad to double tips")
                    }.font(.bun(16,.heavy)).foregroundStyle(Color.cocoa)
                        .lineLimit(1).minimumScaleFactor(0.80)
                        .frame(maxWidth:.infinity,minHeight:46)
                        .enamel(.honey,radius:17,depth:2)
                }.buttonStyle(Press()).accessibilityIdentifier("result.double")
            }
            if d.bonusGranted {
                Text("Tips doubled").font(.bun(15,.bold)).foregroundStyle(Color.mintLeaf)
                    .accessibilityIdentifier("result.doubled")
            } else if let issue=d.bonusIssue {
                let message=issue == .skipped ? "Ad closed early. You kept your tips." :
                    issue == .earned ? "Extra tips weren’t saved." : "No ad available. You kept your tips."
                Text(message).font(.bun(14,.bold)).foregroundStyle(Color.caramel)
                    .multilineTextAlignment(.center)
            }
        }
    }
}
