import SwiftUI

struct GamepadDiagram: View {
    @ObservedObject var session: GamepadSession
    private var symmetric: Bool { session.kind == .playStation }
    private var shell: Color { symmetric ? .white : Color(white:0.21) }

    private func key(_ label: String) -> some View {
        let active = session.pressed.contains(label)
        return Text(label).font(.system(size:14,weight:.bold))
            .foregroundStyle(active ? Color.black : Color.white)
            .frame(width:26,height:26)
            .background(active ? Color.yellow : Color.black.opacity(0.8),in:Circle())
            .overlay(Circle().stroke(.gray.opacity(0.5)))
    }

    private func thumb(_ reading: AxisReading, side: Side) -> some View {
        Circle().fill(.black.opacity(0.8)).frame(width:54,height:54)
            .overlay(Circle().fill(Color(white:0.3)).frame(width:36,height:36)
                .overlay(Circle().stroke(session.pressed.contains(side == .left ? "L3" : "R3") ? Color.yellow : side.tint,lineWidth:2))
                .offset(x:reading.position.x*9,y:-reading.position.y*9))
    }

    private func cluster(_ labels: [String]) -> some View {
        ZStack {
            key(labels[0]).offset(y:25)
            key(labels[1]).offset(x:25)
            key(labels[2]).offset(x:-25)
            key(labels[3]).offset(y:-25)
        }
    }

    var body: some View {
        ZStack {
            ForEach([-1.0,1.0],id:\.self) { sign in
                Capsule().fill(shell).frame(width:114,height:200)
                    .rotationEffect(.degrees(-sign*19)).offset(x:132*sign,y:10)
            }
            RoundedRectangle(cornerRadius:64).fill(shell).frame(width:350,height:144).offset(y:-21)
            if symmetric {
                RoundedRectangle(cornerRadius:9).fill(Color(white:0.2)).frame(width:118,height:56)
                    .overlay {
                        ForEach(Array(session.touch.enumerated()),id:\.offset) { index, point in
                            if point != .zero {
                                Circle().fill(index == 0 ? Color.cyan : .orange).frame(width:8,height:8)
                                    .offset(x:point.x*54,y:-point.y*24)
                            }
                        }
                    }.offset(y:-49)
            } else {
                Text(session.kind == .xbox ? "XBOX" : session.kind == .nintendo ? "SWITCH" : "GAMEPAD")
                    .font(.caption.bold()).tracking(2).foregroundStyle(.white.opacity(0.8)).offset(y:-48)
            }
            thumb(session.left,side:.left).offset(x:symmetric ? -61 : -118,y:symmetric ? 15 : -39)
            thumb(session.right,side:.right).offset(x:61,y:15)
            cluster(["↓","→","←","↑"]).offset(x:symmetric ? -118 : -61,y:symmetric ? -39 : 15)
            cluster(session.kind.face).offset(x:118,y:-39)
        }.frame(width:415,height:230).shadow(color:.black.opacity(0.14),radius:6,y:4)
          .accessibilityHidden(true)
    }
}
