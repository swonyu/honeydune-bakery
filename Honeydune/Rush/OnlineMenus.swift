import SwiftUI

private struct PairedChefs:View {
    let layout:ServiceLayout
    var body:some View {
        let n:CGFloat=layout.compact ? 84:112
        ZStack {
            HStack(spacing:n*0.67) {
                Painting("happy0",n).rotationEffect(.degrees(-8))
                Painting("happy4",n).rotationEffect(.degrees(8))
            }
            VStack(spacing:0) {
                Image(systemName:"globe.americas.fill")
                    .font(.bun(n*0.46,.heavy))
                    .foregroundStyle(Color.mintLeaf,Color.lagoon)
                    .padding(6)
                    .background(Color.lagoon,in:Circle())
                Image(systemName:"arrow.left.arrow.right")
                    .font(.bun(n*0.17,.black)).foregroundStyle(Color.caramel)
                    .padding(.top,4)
            }
        }.frame(maxWidth:.infinity).accessibilityHidden(true)
    }
}

struct OnlineMenu:View {
    let d:RushDirector
    let layout:ServiceLayout
    @State private var phrase=""
    @State private var instructions=false
    @FocusState private var typing:Bool

    private var lobby:TeamLobby {d.desk.lobby}

    var body:some View {
        ServicePanel(layout) {
            VStack(spacing:layout.compact ? 13:17) {
                HStack {
                    Ornament(symbol:"chevron.left",label:"Main menu",action:d.leave)
                        .accessibilityIdentifier("online.home")
                    Spacer()
                    Text("Play online").font(.bun(27,.black)).lineLimit(1)
                        .minimumScaleFactor(0.80).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Ornament(symbol:"questionmark",label:"How online play works") { instructions=true }
                        .accessibilityIdentifier("online.help")
                }
                PairedChefs(layout:layout)
                if let record=d.desk.game.career.teamRecord,record.score>0 {
                    Label("Team best  \(Language.en.number(record.score))",systemImage:"trophy.fill")
                        .font(.bun(16,.heavy)).foregroundStyle(Color.mintLeaf)
                        .accessibilityIdentifier("online.record")
                }
                if lobby.busy {waiting}
                else {
                    if case .error(let message)=lobby.state {
                        Text(message).font(.bun(16,.heavy)).foregroundStyle(Color.cherry)
                            .accessibilityIdentifier("online.error")
                    }
                    if TeamLobby.apple {apple}
                    #if !HONEYDUNE_APP_STORE
                    if !TeamLobby.apple {
                        Text("One kitchen, two chefs").font(.bun(21,.black))
                        Text("Use the same private invitation on both devices. You can play from different networks.")
                            .font(.bun(16,.bold)).foregroundStyle(Color.caramel)
                        room
                    } else {
                        DisclosureGroup("Private playtest room") { room.padding(.top,12) }
                            .font(.bun(16,.heavy)).tint(.mintLeaf)
                    }
                    #endif
                }
                Button(action:d.solo) {
                    Text(d.desk.savedShift == nil ? "Play solo":"Resume solo").font(.bun(17,.heavy)).foregroundStyle(Color.mintLeaf)
                        .frame(maxWidth:.infinity,minHeight:44).contentShape(.rect)
                }.buttonStyle(Press()).accessibilityIdentifier("online.solo")
            }.multilineTextAlignment(.center)
        }
        .alert("Play together",isPresented:$instructions) {
            Button("Got it",role:.cancel) {}
        } message:{ Text(explanation) }
        .onDisappear {phrase=""}
    }

    private var explanation:String {
        let play="You each control one chef. Tap stations to prepare food and pass plates to each other. Both players get tips in their own bakery. Team scores are separate from solo stars."
        if TeamLobby.apple {
            return "Sign in to Game Center. Pick Quick match for another available player or Invite a friend to choose someone. \(play)"
        }
        return "For a private test, one person needs a separate Mac playtest room. Paste the full invitation on both devices. Only share that key with your teammate. \(play)"
    }

    private var waiting:some View {
        VStack(spacing:15) {
            ProgressView().tint(.mintLeaf).controlSize(.large)
                .accessibilityLabel("Connecting")
            Text(lobby.state == .waiting ? "Waiting for another chef" : lobby.state == .matching ? "Finding a chef" : "Joining the kitchen")
                .font(.bun(21,.black)).accessibilityIdentifier("online.waiting")
            if lobby.state == .waiting {
                Text("Open this invitation on the other device. Keep the game open here.")
                    .font(.bun(16,.bold)).foregroundStyle(Color.caramel)
            }
            ServiceButton(text:"Cancel",symbol:"xmark",primary:false,height:47,action:lobby.cancel)
                .accessibilityIdentifier("online.cancel")
        }
    }

    private var apple:some View {
        VStack(spacing:14) {
            if lobby.invited {
                Text("Someone invited you to cook!").font(.bun(19,.black))
                ServiceButton(text:"Accept invite",symbol:"checkmark") {lobby.respond(accept:true)}
                    .accessibilityIdentifier("online.accept")
                Button("Decline") {lobby.respond(accept:false)}
                    .font(.bun(17,.bold)).foregroundStyle(Color.cherry).frame(minHeight:44)
                    .accessibilityIdentifier("online.decline")
            } else {
                Text("Find another chef with Game Center. You’ll share the tickets and each earn tips.")
                    .font(.bun(17,.bold)).foregroundStyle(Color.caramel)
                ServiceButton(text:"Quick match",symbol:"globe") {lobby.find(invite:false)}
                    .accessibilityIdentifier("online.quick")
                ServiceButton(text:"Invite a friend",symbol:"person.badge.plus",primary:false) {
                    lobby.find(invite:true)
                }.accessibilityIdentifier("online.invite")
            }
        }
    }

    #if !HONEYDUNE_APP_STORE
    private var room:some View {
        VStack(spacing:13) {
            HStack(spacing:8) {
                SecureField("Room invitation",text:$phrase)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .privacySensitive()
                    .focused($typing)
                    .onSubmit(join)
                    .submitLabel(.join)
                    .font(.bun(17,.semibold))
                    .multilineTextAlignment(.leading)
                    .frame(minHeight:46)
                    .padding(.horizontal,11)
                    .background(Color.white,in:RoundedRectangle(cornerRadius:14))
                    .overlay(RoundedRectangle(cornerRadius:14).stroke(Color.caramel,lineWidth:2))
                    .accessibilityIdentifier("online.link")
                PasteButton(payloadType:String.self) { values in
                    phrase=String((values.first ?? "").prefix(512))
                    typing=false
                }.buttonBorderShape(.roundedRectangle(radius:14)).tint(.mintLeaf)
                    .labelStyle(.iconOnly).controlSize(.large)
                    .accessibilityLabel("Paste invitation")
            }
            ServiceButton(text:"Join room",symbol:"person.2.fill",action:join)
                .accessibilityIdentifier("online.join")
            Text("Start a room on your Mac. Share the invitation only with your teammate.")
                .font(.bun(15,.semibold)).foregroundStyle(Color.caramel)
                .lineLimit(nil).fixedSize(horizontal:false,vertical:true)
                .padding(.top,3)
        }
    }
    private func join() {
        typing=false
        lobby.join(phrase)
        if lobby.busy {phrase=""}
    }
    #endif
}

struct PairBrief:View {
    let d:RushDirector
    let layout:ServiceLayout

    var body:some View {
        if let t=d.team {
            if t.phase == .joining {
                ServicePanel(layout) {
                    VStack(spacing:19) {
                        PairedChefs(layout:layout)
                        Text("Setting the table").font(.bun(26,.black))
                        ProgressView().tint(.mintLeaf)
                        WarmButton(title:"Leave",shade:.butter,action:d.newSearch)
                    }
                }
            } else {
                VStack(spacing:10) {
                    HStack(spacing:10) {
                        Ornament(symbol:"xmark",label:"Leave room",action:d.newSearch)
                            .accessibilityIdentifier("pair.leave")
                        VStack(spacing:1) {
                            Text("ROUND \(t.round)").font(.bun(13,.black)).tracking(1)
                                .foregroundStyle(Color.caramel)
                            Text(d.kitchen.title).font(.bun(24,.black)).lineLimit(1).minimumScaleFactor(0.67)
                        }
                        .padding(.horizontal,9).frame(maxWidth:.infinity,minHeight:57)
                        .enamel(.vanilla,radius:23)
                        .accessibilityElement(children:.ignore)
                        .accessibilityLabel("Round \(t.round), \(d.kitchen.title)")
                        .accessibilityAddTraits(.isHeader)
                        VStack(spacing:0) {
                            Painting("star",27)
                            Text("\(d.kitchen.goal) orders").font(.bun(13,.heavy))
                        }.padding(.horizontal,9).frame(minHeight:57).enamel(.butter,radius:20)
                            .accessibilityElement(children:.ignore)
                            .accessibilityLabel("Serve \(d.kitchen.goal) orders for a star")
                    }
                    HStack(spacing:8) {
                        identity(t.name,t.image,"You",true)
                        identity(t.friend,t.other,t.partnerReady ? "Ready":"Partner",false)
                    }
                    Spacer()
                    HStack(spacing:11) {
                        Painting(d.kitchen.menu[min(t.seat,d.kitchen.menu.count-1)].art,48)
                        Text(d.kitchen.teamNote).font(.bun(layout.compact ? 15:17,.bold))
                            .minimumScaleFactor(0.74).lineLimit(3).frame(maxWidth:.infinity,alignment:.leading)
                    }.padding(11).enamel(.vanilla,radius:21)
                        .accessibilityElement(children:.ignore)
                        .accessibilityLabel(d.kitchen.teamNote)
                    if !t.ready {
                        ServiceButton(text:"Ready as \(t.name)",symbol:"checkmark",action:d.teamReady)
                            .accessibilityIdentifier("pair.ready")
                    } else {
                        HStack(spacing:9) {
                            ProgressView().tint(.white).accessibilityHidden(true)
                            Text("Waiting for \(t.friend)").font(.bun(19,.black)).foregroundStyle(Color.white)
                        }.frame(maxWidth:.infinity,minHeight:53)
                            .enamel(.mintLeaf,radius:24)
                            .accessibilityIdentifier("pair.pending")
                    }
                }
                .padding(.top,layout.compact ? 4:11).padding(.bottom,12).padding(.horizontal,13)
            }
        }
    }

    private func identity(_ name:String,_ art:String,_ mark:String,_ primary:Bool)->some View {
        HStack(spacing:6) {
            Painting(art,layout.compact ? 39:47)
            VStack(alignment:.leading,spacing:-1) {
                Text(name).font(.bun(18,.black))
                Text(mark).font(.bun(14,.heavy))
            }.frame(minWidth:60,alignment:.leading)
        }.frame(maxWidth:.infinity,minHeight:layout.compact ? 45:52)
            .enamel(primary ? .lagoon:.vanilla,radius:20)
            .accessibilityElement(children:.combine)
            .accessibilityIdentifier(primary ? "pair.you":"pair.other")
    }
}

struct PairTimer:View {
    let d:RushDirector
    let layout:ServiceLayout
    @State private var confirm=false

    var body:some View {
        if let t=d.team {
            if t.held || t.takingBreak {
                ServicePanel(layout) {
                    VStack(spacing:15) {
                        Painting(t.takingBreak ? t.image:t.other,105)
                        Text(t.takingBreak ? "Paused":"\(t.friend) paused")
                            .font(.bun(27,.black))
                        Text("The kitchen closes in \(t.timeout)s")
                            .font(.bun(17,.heavy)).foregroundStyle(Color.caramel).monospacedDigit()
                        if t.takingBreak {
                            ServiceButton(text:"Resume",symbol:"play.fill",action:d.resume)
                                .accessibilityIdentifier("pair.resume")
                        } else {
                            Text("Waiting for your partner to return.")
                                .font(.bun(16,.bold)).multilineTextAlignment(.center)
                        }
                        Button("Leave room") {confirm=true}
                            .font(.bun(17,.heavy)).foregroundStyle(Color.cherry)
                            .frame(minHeight:44).accessibilityIdentifier("pair.pauseLeave")
                    }
                }
                .alert("Leave this kitchen?",isPresented:$confirm) {
                    Button("Stay",role:.cancel){}
                    Button("Leave",role:.destructive,action:d.newSearch)
                } message:{Text("This will end the shift for both chefs.")}
            } else if t.phase == .countdown {
                VStack(spacing:16) {
                    Text(t.count==0 ? "Go!":"\(t.count)")
                        .font(.bun(83,.black)).foregroundStyle(Color.cocoa)
                        .frame(width:148,height:148).enamel(.butter,radius:74,depth:6)
                        .accessibilityIdentifier("pair.countdown")
                    HStack(spacing:6) {
                        Painting(t.image,44)
                        Text("You’re \(t.name)").font(.bun(23,.black))
                    }.padding(.horizontal,16).padding(.vertical,5).enamel(.vanilla,radius:29)
                }
            } else {
                HStack(spacing:10) {
                    ProgressView().tint(.mintLeaf)
                    Text("Counting tips").font(.bun(21,.black))
                }.padding(20).enamel()
            }
        }
    }
}

struct PairClosed:View {
    let d:RushDirector
    let layout:ServiceLayout
    var body:some View {
        ServicePanel(layout) {
            VStack(spacing:16) {
                Painting("friend4",99)
                Text("Room closed").font(.bun(30,.black))
                Text(d.notice ?? TeamIssue.left.explanation)
                    .font(.bun(17,.bold)).foregroundStyle(Color.caramel).multilineTextAlignment(.center)
                    .accessibilityIdentifier("pair.issue")
                ServiceButton(text:"Find a new match",symbol:"globe",action:d.newSearch)
                    .accessibilityIdentifier("pair.new")
                ServiceButton(text:d.desk.savedShift == nil ? "Play solo":"Resume solo",symbol:"play.fill",primary:false,action:d.solo)
                    .accessibilityIdentifier("pair.solo")
                Button("Main menu",action:d.leave).font(.bun(17,.heavy)).frame(minHeight:44)
                    .buttonStyle(Press()).accessibilityIdentifier("pair.home")
            }
        }
    }
}

struct TeamEndButtons:View {
    let d:RushDirector
    let team:TeamDisplay
    var body:some View {
        VStack(spacing:12) {
            if team.canRepeat {
                if team.partnerAgain && !team.repeatRequested {
                    Text("\(team.friend) wants another shift.").font(.bun(16,.heavy)).foregroundStyle(Color.mintLeaf)
                }
                if team.repeatRequested {
                    HStack(spacing:8) {
                        ProgressView().tint(.mintLeaf)
                        Text("Waiting for \(team.friend)").font(.bun(17,.heavy))
                    }.frame(minHeight:50)
                } else {
                    ServiceButton(text:"Another shift",symbol:"arrow.right",action:d.teamReplay)
                        .accessibilityIdentifier("pair.repeat")
                }
            } else {
                Text(team.left ? "\(team.friend) left the room.":"That’s a wrap for this room.")
                    .font(.bun(15,.bold)).foregroundStyle(Color.caramel)
            }
            HStack(spacing:12) {
                Ornament(symbol:"house.fill",label:"Main menu",action:d.leave).accessibilityIdentifier("result.home")
                ServiceButton(text:"New match",symbol:"globe",primary:false,height:45,action:d.newSearch)
                    .accessibilityIdentifier("pair.new")
            }.padding(.top,4)
        }
    }
}

/// Five predefined replies keep play on the board. Each one is a small
/// integer over the network and is translated by the receiving game.
struct TeamSignals:View {
    let d:RushDirector
    let team:TeamDisplay
    let layout:ServiceLayout
    var body:some View {
        ZStack(alignment:.bottom) {
            Color.clear.contentShape(.rect).onTapGesture {d.signalsOpen=false}
                .accessibilityHidden(true)
            VStack(spacing:10) {
                HStack(spacing:6) {
                    Painting(team.other,42)
                    Text("Tell \(team.friend)").font(.bun(20,.black))
                    Spacer()
                    Text("Clock running").font(.bun(13,.heavy)).foregroundStyle(Color.caramel)
                }
                Grid(horizontalSpacing:9,verticalSpacing:9) {
                    ForEach(0..<3,id:\.self) { row in
                        GridRow {choice(row*2); choice(row*2+1)}
                    }
                }
            }
            .padding(13).enamel(.vanilla,radius:25,depth:4)
            .shadow(color:Color.cocoa.opacity(0.23),radius:8,y:4)
            .padding(.horizontal,16).padding(.bottom,layout.wheelSize+7)
            .accessibilityElement(children:.contain)
            .accessibilityAddTraits(.isModal)
        }
    }
    private func choice(_ index:Int)->some View {
        let cancel=index==TeamDisplay.signals.count
        let text=cancel ? "Close":TeamDisplay.signals[index]
        return Button {
            if cancel {d.signalsOpen=false} else {d.signal(index)}
        } label:{
            HStack(spacing:7) {
                Image(systemName:cancel ? "xmark":TeamDisplay.icons[index])
                    .font(.bun(16,.heavy)).foregroundStyle(cancel ? Color.caramel:Color.mintLeaf)
                Text(text).font(.bun(17,.heavy))
            }
            .lineLimit(1).minimumScaleFactor(0.72)
            .frame(maxWidth:.infinity,minHeight:46)
            .enamel(cancel ? .white:.butter,radius:18,depth:2)
        }
        .buttonStyle(Press()).accessibilityLabel(text)
        .disabled(!cancel && !team.canSignal)
        .opacity(cancel || team.canSignal ? 1:0.6)
        .accessibilityIdentifier(cancel ? "signal.close":"signal.\(index)")
    }
}
