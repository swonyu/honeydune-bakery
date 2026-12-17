import SwiftUI

struct ReferenceCover<Content:View>:View {
    let d:RushDirector
    let layout:ServiceLayout
    let title:String
    let art:String
    let records:(()->Void)?
    let content:Content

    init(_ d:RushDirector,_ layout:ServiceLayout,_ title:String,_ art:String,records:(()->Void)?=nil,@ViewBuilder content:()->Content){
        self.d=d
        self.layout=layout
        self.title=title
        self.art=art
        self.records=records
        self.content=content()
    }
    var body:some View {
        VStack(spacing:0) {
            HStack(spacing:10) {
                HStack(spacing:10) {
                    Painting(art,layout.compact ? 42:54)
                    Text(title).font(.bun(layout.compact ? 24:28,.black))
                        .lineLimit(1).minimumScaleFactor(0.8)
                }.accessibilityElement(children:.ignore)
                    .accessibilityLabel(title).accessibilityAddTraits(.isHeader)
                Spacer(minLength:0)
                if let records {
                    Button(action:records) {
                        HStack(spacing:5) {
                            Image(systemName:"trophy.fill")
                            if layout.width>=370 {Text("Records")}
                        }.font(.bun(15,.heavy))
                            .foregroundStyle(Color.cocoa)
                            .padding(.horizontal,layout.width>=370 ? 11:0)
                            .frame(minWidth:44,minHeight:44)
                            .enamel(.honey,radius:22)
                    }.buttonStyle(Press())
                        .accessibilityLabel("Kitchen records and postcards")
                        .accessibilityIdentifier("kitchen.records")
                }
                Ornament(symbol:"xmark",label:"Close",action:d.closeDetail)
                    .accessibilityIdentifier("kitchen.close")
            }
            .padding(.horizontal,14).padding(.vertical,layout.compact ? 6:9)
            .background(Color.butter)
            Rectangle().fill(Color.crust.opacity(0.39)).frame(height:2)
            ScrollView {
                content.padding(.horizontal,14).padding(.top,layout.compact ? 8:12)
                    .padding(.bottom,layout.compact ? 12:20)
                    .frame(maxWidth:490)
            }.frame(maxWidth:.infinity).scrollBounceBehavior(.basedOnSize)
            if !d.desk.adFree {
                SponsorFooter(ads:d.desk.ads,l:.en,size:CGSize(width:min(548,layout.width-24),height:min(layout.safeHeight,940)))
            }
        }
        .frame(maxWidth:552,maxHeight:art=="crown" ? 802:940)
        .background(Color.vanilla)
        .clipShape(RoundedRectangle(cornerRadius:27,style:.continuous))
        .overlay(RoundedRectangle(cornerRadius:27,style:.continuous).stroke(Color.crust,lineWidth:3))
        .padding(.horizontal,layout.short ? 6:10)
        .padding(.vertical,layout.short ? 5:10)
    }
}

struct KitchenList: View {
    let d:RushDirector
    let layout:ServiceLayout

    @ViewBuilder var body:some View {
        if let area=d.album {
            KitchenRecords(d:d,layout:layout,area:area)
        } else {
            list
        }
    }

    private var list:some View {
        let area=d.mapArea
        let run=d.desk.game.career
        let title="Kitchens"
        return ReferenceCover(d,layout,title,"map",records:d.showRecords) {
            VStack(spacing:layout.compact ? 9:15) {
                HStack {
                    Text("\(run.cleared) / 30 cleared")
                    Spacer(minLength:6)
                    Painting("star",layout.compact ? 21:26)
                    Text("\(run.stars) / 90")
                }.font(.bun(15,.heavy))
                    .lineLimit(1).minimumScaleFactor(0.77)
                    .padding(.horizontal,2)
                districtPicker(area)
                HStack(spacing:6) {
                    ForEach(District.allCases) { item in
                        Button { change(to:item) } label: {
                            DistrictWindow(area:item,selected:item==area,height:layout.compact ? 44:51)
                        }.buttonStyle(Press())
                            .accessibilityLabel(item.name.english)
                            .accessibilityAddTraits(item==area ? .isSelected:[])
                            .accessibilityIdentifier("district.\(item.id)")
                    }
                }
                daily(run)
                VStack(spacing:layout.compact ? 5:7) {
                    ForEach(ServiceBook.all.filter{$0.district==area}) { k in
                        row(k,run:run)
                    }
                }
                if !d.isOpen((area.id*6)+6) {
                    Text("Earn one star to open the next kitchen.")
                        .font(.bun(15,.bold)).foregroundStyle(Color.caramel)
                        .multilineTextAlignment(.center)
                }
            }
        }
    }

    private func districtPicker(_ area:District) -> some View {
        HStack {
            Ornament(symbol:"chevron.left",label:"Previous district") {
                change(to:District.allCases[(area.id+4)%5])
            }.accessibilityIdentifier("district.previous")
            Spacer(minLength:0)
            Text(area.name.english).font(.bun(23,.black)).lineLimit(1)
                .minimumScaleFactor(0.72)
                .accessibilityIdentifier("district.name")
            Spacer(minLength:0)
            Ornament(symbol:"chevron.right",label:"Next district") {
                change(to:District.allCases[(area.id+1)%5])
            }.accessibilityIdentifier("district.next")
        }
    }

    private func change(to area:District) {
        d.mapArea=area
        d.desk.feedback(.flip)
    }

    private func row(_ k:Kitchen,run:RushLedger) -> some View {
        let best=run.record(k.id)
        let locked = !d.isOpen(k.id)
        let current=k.id==d.kitchen.id && d.style != .daily
        let score=best.score>0 ? "Best \(Language.en.number(best.score))":"Serve \(k.goal)"
        return Button {d.change(to:k.id)} label: {
            HStack(spacing:9) {
                if locked {
                    Painting("lock",32).frame(width:38,height:38)
                } else {
                    Text(k.arc)
                        .font(.bun(17,.black)).foregroundStyle(.white)
                        .frame(width:38,height:38)
                        .background(Color.mintLeaf,in:Circle())
                }
                VStack(alignment:.leading,spacing:1) {
                    Text(k.title).font(.bun(17,.heavy)).lineLimit(1).minimumScaleFactor(0.74)
                    Text(locked ? "Kitchen \(k.id)" : score).font(.bun(13,.bold))
                        .foregroundStyle(current ? Color.cocoa:Color.caramel)
                }
                Spacer(minLength:0)
                if !locked {
                    StarLine(count:best.stars,size:layout.width<366 ? 19:23)
                    Image(systemName:"chevron.right").foregroundStyle(Color.crust)
                        .font(.bun(14,.black))
                } else {
                    Painting(k.menu.first?.art ?? "treat0",37).opacity(0.67)
                }
            }
            .padding(.horizontal,10)
            .frame(minHeight:layout.compact ? 46:55)
            .background((current ? Color.lagoon:locked ? Color.butter.opacity(0.35):.butter),
                        in:RoundedRectangle(cornerRadius:17,style:.continuous))
            .contentShape(.rect)
        }
        .buttonStyle(Press()).disabled(locked)
        .accessibilityLabel("Kitchen \(k.id), \(k.title)")
        .accessibilityValue(locked ? "Locked":"\(best.stars) stars, \(score)")
        .accessibilityIdentifier("level.\(k.id)")
    }

    private func daily(_ run:RushLedger)->some View {
        let key=RushLedger.dateKey()
        let today=ServiceBook.kitchen(RushLedger.dailyKitchen(on:key))
        let label=run.today.flatMap { day in day.date==key ? "Best \(day.score)":nil } ?? "Changes at midnight UTC"
        return Button(action:d.daily) {
            HStack(spacing:9) {
                Painting("compass",layout.compact ? 40:52)
                VStack(alignment:.leading,spacing:layout.compact ? 1:3) {
                    if layout.compact {
                        HStack(spacing:5) {
                            Text("Daily rush").font(.bun(17,.black))
                            Text("·").font(.bun(15,.heavy))
                            Text(today.title).font(.bun(15,.bold))
                        }
                    } else {
                        Text("Daily rush").font(.bun(20,.black))
                        Text(today.title).font(.bun(16,.heavy))
                    }
                    Text(label).font(.bun(13,.bold)).foregroundStyle(Color.caramel)
                }.lineLimit(1).minimumScaleFactor(0.74)
                Spacer(minLength:0)
                Image(systemName:"play.fill").font(.bun(19,.black)).foregroundStyle(Color.mintLeaf)
            }.padding(layout.compact ? 8:12).enamel(.butter,radius:20,depth:3)
        }
        .buttonStyle(Press()).accessibilityIdentifier("kitchen.daily")
    }
}

private struct DistrictWindow:View {
    let area:District
    let selected:Bool
    let height:CGFloat
    var body:some View {
        let frame=RoundedRectangle(cornerRadius:14,style:.continuous)
        GeometryReader { geo in
            Image(decorative:area.art).resizable().interpolation(.high).scaledToFill()
                .frame(width:geo.size.width,height:height,alignment:.center)
                .clipShape(frame)
                .overlay(frame.strokeBorder(selected ? Color.mintLeaf:Color.crust,lineWidth:selected ? 3:2))
                .overlay(frame.inset(by:3).strokeBorder(Color.vanilla.opacity(selected ? 1:0.58),lineWidth:1.4))
                .background(frame.fill(Color.crust).offset(y:selected ? 1:2))
                .overlay(alignment:.bottomTrailing) {
                    if selected {
                        Image(systemName:"checkmark.circle.fill").font(.bun(16,.black))
                            .foregroundStyle(.white,Color.mintLeaf)
                            .background(Color.vanilla,in:Circle())
                            .offset(x:1,y:2)
                    }
                }
        }.frame(height:height)
            .contentShape(.rect)
            .accessibilityHidden(true)
    }
}

struct RecipeFile:View {
    let d:RushDirector
    let layout:ServiceLayout

    var body:some View {
        let rest=Treat.allCases.filter{!d.kitchen.menu.contains($0)}
        ReferenceCover(d,layout,"Recipe book","journal") {
            VStack(alignment:.leading,spacing:15) {
                Text(d.kitchen.title).font(.bun(22,.black)).accessibilityAddTraits(.isHeader)
                Text(d.kitchen.note).font(.bun(16,.bold)).foregroundStyle(Color.caramel)
                ForEach(d.kitchen.menu) { dish in recipe(dish) }
                Text("At the counter").font(.bun(22,.black)).accessibilityAddTraits(.isHeader)
                tips
                if !rest.isEmpty {
                    Text("Around the bay").font(.bun(22,.black)).accessibilityAddTraits(.isHeader)
                    ForEach(rest) { dish in recipe(dish) }
                }
            }
        }
    }

    private func recipe(_ dish:Treat) -> some View {
        let line=dish.steps.map(\.title).joined(separator:"  ›  ")
        return HStack(spacing:10) {
            Painting(dish.art,layout.width<365 ? 52:64)
            VStack(alignment:.leading,spacing:4) {
                Text(dish.title).font(.bun(18,.black))
                Text(line).font(.bun(15,.heavy)).foregroundStyle(Color.caramel)
                    .fixedSize(horizontal:false,vertical:true)
            }
            Spacer(minLength:0)
        }
        .padding(.horizontal,9).padding(.vertical,10)
        .enamel(.butter,radius:19,depth:2)
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(dish.title)
        .accessibilityValue(dish.steps.map(\.title).joined(separator:", then "))
        .accessibilityIdentifier("recipe.\(dish.id)")
    }

    private var tips:some View {
        VStack(alignment:.leading,spacing:13) {
            tip("hand.tap.fill","Tap stations in order to plan up to four more stops. Tap the floor to change course.")
            tip("arrow.left.arrow.right","Swap chefs to work on a second dish. Each chef finishes the route you gave them.")
            tip("paperplane.fill","Pass a dish to the other chef within four tiles. A shared dish earns extra points.")
            tip("bell.fill","Serve at a gold bell before the ticket runs out. Fast deliveries build a chain.")
            tip("flame.fill","Ovens and kettles stay hot. If food burns, put it in the green compost bin.")
            tip("bolt.fill","Drag the stick to walk. Dash to sprint and tap Use at a station.")
            tip("ferry.fill","Across water, tap a sky tray to send food. Swap chefs and tap the other tray to collect it.")
            tip("flag.checkered","Practice has no clock, burnt food, stars or tips. Tap Pause, then Finish when you’re ready.")
        }
    }
    private func tip(_ glyph:String,_ text:String)->some View {
        HStack(alignment:.top,spacing:10) {
            Image(systemName:glyph).font(.bun(19,.bold))
                .foregroundStyle(Color.mintLeaf).frame(width:26)
                .accessibilityHidden(true)
            Text(text).font(.bun(16,.bold)).fixedSize(horizontal:false,vertical:true)
        }
    }
}
