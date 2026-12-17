import SwiftUI

struct KitchenRecords:View {
    let d:RushDirector
    let layout:ServiceLayout
    let area:District
    private var ledger:RushLedger { d.desk.game.career }

    var body:some View {
        ReferenceCover(d,layout,"Records","crown") {
            VStack(spacing:layout.compact ? 11:16) {
                HStack(spacing:0) {
                    total("Shifts",ledger.finished)
                    divider
                    total("Dishes",ledger.totalDishes)
                    divider
                    total("Tips",ledger.lifetimeTips)
                }.padding(.vertical,10).background(.white.opacity(0.65),in:.rect(cornerRadius:18))
                    .accessibilityIdentifier("records.totals")
                HStack {
                    Ornament(symbol:"chevron.left",label:"Previous postcard") {turn(-1)}
                        .accessibilityIdentifier("records.previous")
                    Spacer(minLength:3)
                    VStack(spacing:2) {
                        Text("Postcards").font(.bun(22,.black))
                        Text("\(ledger.cleared/6) of 5 collected")
                            .font(.bun(14,.bold)).foregroundStyle(Color.caramel)
                            .accessibilityIdentifier("records.collected")
                    }.lineLimit(1).minimumScaleFactor(0.78)
                    Spacer(minLength:3)
                    Ornament(symbol:"chevron.right",label:"Next postcard") {turn(1)}
                        .accessibilityIdentifier("records.next")
                }
                postcard
                if let score=ledger.teamRecord {
                    line("Team best",record:score,art:"lifebuoy")
                }
                if let score=ledger.stages.max(by:{$0.score<$1.score}),score.score>0 {
                    line("Solo best",record:score,art:"toque")
                }
                if ledger.totalLinked>0 {
                    Text("\(Language.en.number(ledger.totalLinked)) chef handoffs served")
                        .font(.bun(15,.heavy)).foregroundStyle(Color.mintLeaf)
                }
            }
        }
    }

    private var divider:some View {
        Rectangle().fill(Color.butter).frame(width:2,height:33)
    }

    private func total(_ label:String,_ value:Int)->some View {
        VStack(spacing:2) {
            Text(Language.en.number(value)).font(.bun(21,.black)).monospacedDigit()
                .minimumScaleFactor(0.57).lineLimit(1)
            Text(label).font(.bun(14,.bold)).foregroundStyle(Color.caramel)
        }.padding(.horizontal,4).frame(maxWidth:.infinity)
            .accessibilityElement(children:.combine)
    }

    private func line(_ name:String,record:ServiceRecord,art:String)->some View {
        HStack(spacing:8) {
            Painting(art,36)
            Text(name).font(.bun(17,.heavy))
            Spacer(minLength:0)
            Text(Language.en.number(record.score)).font(.bun(21,.black)).monospacedDigit()
        }.lineLimit(1).minimumScaleFactor(0.7)
            .padding(.vertical,3).padding(.horizontal,10)
            .background(Color.butter.opacity(0.58),in:.rect(cornerRadius:15))
            .accessibilityElement(children:.combine)
    }

    private func turn(_ step:Int) {
        let all=District.allCases
        d.album=all[(area.id+step+all.count)%all.count]
        d.desk.feedback(.flip)
    }

    private var postcard:some View {
        let end=6*(area.id+1)
        let collected=ledger.cleared>=end
        let found=ledger.stages[(end-6)..<end].reduce(0){$0+$1.stars}
        let note=collected ? message:"Clear kitchens \(end-5) to \(end) in solo rush to read this postcard."
        let imageWidth:CGFloat=layout.width<350 ? 88:layout.compact ? 102:120
        let height=imageWidth*1.45
        return HStack(spacing:12) {
            Image(decorative:area.art).resizable().interpolation(.high).scaledToFill()
                .frame(width:imageWidth,height:height)
                .clipShape(.rect(cornerRadius:9)).saturation(collected ? 1:0.1)
                .overlay {
                    if !collected {
                        Color.butter.opacity(0.48).clipShape(.rect(cornerRadius:9))
                        Painting("lock",53)
                    }
                }.overlay(alignment:.bottomTrailing) {
                    if collected {
                        Painting(area.specialty.art,38)
                            .padding(4).background(Color.vanilla,in:Circle())
                            .overlay(Circle().strokeBorder(Color.cherry,style:StrokeStyle(lineWidth:2,dash:[3,2])))
                            .rotationEffect(.degrees(-12)).offset(x:5,y:4)
                    }
                }
            VStack(alignment:.leading,spacing:7) {
                HStack(spacing:3) {
                    Painting("star",21)
                    Text("\(found) / 18").font(.bun(14,.heavy)).foregroundStyle(Color.caramel)
                }
                Text(area.name.english).font(.bun(layout.compact ? 18:20,.black))
                    .lineLimit(1).minimumScaleFactor(0.75)
                Text(note).font(.bun(layout.compact ? 14:16,.semibold))
                    .fixedSize(horizontal:false,vertical:true)
                if collected {
                    Text(area.id.isMultiple(of:2) ? "Safi":"Inky")
                        .font(.system(size:18,weight:.bold,design:.serif).italic()).foregroundStyle(Color.mintLeaf)
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
        }.padding(10).background(Color.white,in:.rect(cornerRadius:15))
            .overlay(RoundedRectangle(cornerRadius:15).strokeBorder(Color.crust,lineWidth:2))
            .background(RoundedRectangle(cornerRadius:15).fill(Color.butter).offset(y:3))
            .accessibilityElement(children:.combine)
            .accessibilityIdentifier("records.card")
    }

    private var message:String {
        switch area {
        case .palm: "Our first tip is still under the till. Inky says it holds the whole shop up."
        case .rose: "I counted nine petals in my hat after work. Safi found ten in a bun."
        case .pier: "The ferry blew its horn just as we served the last plate. I bowed."
        case .mountain: "We sent a box of fudge up in a balloon. It came back full of peaches."
        case .palace: "We lit a lantern for every kitchen. I kept the smallest one for our first shop."
        }
    }
}
