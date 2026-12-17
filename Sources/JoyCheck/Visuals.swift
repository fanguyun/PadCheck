import SwiftUI
import simd

extension Side {
    var tint: Color { self == .left ? Color(red:0.03,green:0.72,blue:0.89) : Color(red:1,green:0.30,blue:0.27) }
}

enum LeftGrip: String, CaseIterable {
    case vertical = "竖握", horizontal = "横握"

    var angle: Double { self == .horizontal ? -90 : 0 }

    func labels(for key: String) -> (primary: String, secondary: String)? {
        let letter: String
        switch key {
        case "↑": letter = "Y"
        case "→": letter = "X"
        case "↓": letter = "A"
        case "←": letter = "B"
        default: return nil
        }
        return self == .horizontal ? (letter, key) : (key, letter)
    }
}

struct Controller: View {
    let state: PadData
    var rotates = false
    var grip: LeftGrip? = nil
    var side: Side { state.side }
    var left: Bool { side == .left }
    var ink: Color { Color(white: 0.14) }
    var orientation: simd_quatd { rotates ? state.sensors.orientation : simd_quatd(real:1,imag:.zero) }

    func button(_ name: String, width: CGFloat = 26, height: CGFloat = 26) -> some View {
        let active = state.live && state.pressed.contains(name)
        let labels = grip?.labels(for:name)
        return HStack(spacing:1) {
            Text(labels?.primary ?? name)
                .font(.system(size: name.count > 1 ? 9 : 14, weight: .bold, design: .rounded))
            if let labels {
                Text(labels.secondary).font(.system(size:10,weight:.semibold,design:.rounded))
            }
        }
            .fixedSize()
            .rotationEffect(.degrees(-(grip?.angle ?? 0)))
            .foregroundStyle(active ? Color.black : Color.white)
            .frame(width:labels == nil ? width : 32,height:labels == nil ? height : 32)
            .background(active ? Color.yellow : ink, in: Capsule())
            .shadow(color:.black.opacity(0.28),radius:1,y:2)
    }

    var body: some View {
        let axis = simd_length(orientation.imag) < 0.000001 ? Vector(0,0,1) : orientation.axis
        let shape = UnevenRoundedRectangle(topLeadingRadius:left ? 50 : 10, bottomLeadingRadius:left ? 50 : 10,
                                           bottomTrailingRadius:left ? 10 : 50, topTrailingRadius:left ? 10 : 50)
        let stick = state.live ? state.stick : .zero
        ZStack {
            RoundedRectangle(cornerRadius:5).fill(ink).frame(width:17,height:237).offset(x:left ? 56 : -56)
            ForEach(0..<5,id: \.self) { depth in
                shape.fill(side.tint).brightness(-0.25).offset(x:0,y:CGFloat(depth)+2)
            }
            shape.fill(LinearGradient(colors:[side.tint.opacity(0.82),side.tint],startPoint:.topLeading,endPoint:.bottomTrailing))
                .overlay(shape.stroke(.white.opacity(0.4),lineWidth:1))
            button(left ? "−" : "+",width:20,height:20).offset(x:left ? 33 : -33,y:-107)
            HStack(spacing:3) {
                button(left ? "L" : "R",width:33,height:16)
                button(left ? "ZL" : "ZR",width:33,height:16)
            }.offset(y:-136)
            ForEach(0..<2,id: \.self) { position in
                button((position == 0) == left ? "SL" : "SR",width:17,height:36)
                    .offset(x:left ? 62 : -62,y:position == 0 ? -78 : 78)
            }
            ZStack {
                Circle().fill(Color.black.opacity(0.78)).frame(width:60,height:60)
                Circle().fill(LinearGradient(colors:[Color(white:0.32),ink],startPoint:.top,endPoint:.bottom))
                    .overlay(Circle().stroke(state.live && state.pressed.contains("摇杆") ? Color.yellow : Color.black.opacity(0.6),lineWidth:3))
                    .overlay(Circle().stroke(Color.white.opacity(0.17)).padding(6))
                    .frame(width:48,height:48).shadow(radius:2,y:3)
                    .offset(x:stick.x*9,y:-stick.y*9)
            }.offset(y:left ? -62 : 32)
            ZStack {
                ForEach(0..<4,id: \.self) { index in
                    button(side.face[index]).offset(x:[0,28,0,-28][index],y:[-28,0,28,0][index])
                }
            }.offset(y:left ? 30 : -56)
            button(left ? "截图" : "HOME",width:32,height:24).offset(x:left ? 23 : -23,y:95)
        }
        .frame(width:114,height:263)
        .rotation3DEffect(.radians(orientation.angle),axis:(x:-axis.x,y:axis.y,z:-axis.z),perspective:0.38)
        .rotationEffect(.degrees(grip?.angle ?? 0))
        .frame(width:grip == .horizontal ? 263 : 114,height:grip == .horizontal ? 114 : 263)
        .opacity(state.connected ? 1 : 0.44)
        .shadow(color:side.tint.opacity(0.18),radius:13,y:9)
        .accessibilityElement(children:.ignore).accessibilityLabel(side.title + " · " + state.connection)
    }
}

struct StickPlot: View {
    let position: Stick
    let trailPoints: [Stick]
    let zone: Double
    let side: Side
    let live: Bool

    init(state: PadData) {
        position = state.stick
        trailPoints = state.path
        zone = 0.08
        side = state.side
        live = state.live
    }

    init(reading: AxisReading, side: Side) {
        position = reading.position
        trailPoints = reading.trail
        zone = reading.deadZone
        self.side = side
        live = true
    }
    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x:size.width/2,y:size.height/2)
            let radius = min(center.x, center.y) * 0.83
            func point(_ value: Stick) -> CGPoint {
                CGPoint(x:center.x + value.x*radius, y:center.y - value.y*radius)
            }
            func circle(_ distance: Double) -> Path {
                Path(ellipseIn:CGRect(x:center.x-distance,y:center.y-distance,width:2*distance,height:2*distance))
            }
            for scale in [0.25,0.5,0.75,1] {
                context.stroke(circle(radius*scale),with:.color(.secondary.opacity(0.4)))
            }
            var grid = Path()
            for angle in 0..<8 {
                let radians = Double(angle) * .pi / 4
                grid.move(to:center)
                grid.addLine(to:point(Stick(cos(radians),sin(radians))))
            }
            context.stroke(grid,with:.color(.secondary.opacity(0.33)))
            context.fill(circle(radius*zone),with:.color(.green.opacity(0.28)))
            var trail = Path()
            for (index,value) in trailPoints.enumerated() {
                if index == 0 { trail.move(to:point(value)) } else { trail.addLine(to:point(value)) }
            }
            context.stroke(trail,with:.color(side.tint.opacity(0.65)),lineWidth:2)
            if live {
                let cursor = point(position)
                context.fill(Path(ellipseIn:CGRect(x:cursor.x-6,y:cursor.y-6,width:12,height:12)),with:.color(side.tint))
            }
        }.frame(height:265)
    }
}
