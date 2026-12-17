import SwiftUI
import GameController

struct UniversalPanel: View {
    @ObservedObject var hub: Hub
    @Binding var selectedID: UUID?
    let session: GamepadSession?

    var body: some View {
        VStack(spacing:16) {
            HStack {
                Text("通用手柄").font(.title.bold())
                Spacer()
                if let session {
                    Picker("选择手柄",selection:$selectedID) {
                        ForEach(Array(hub.sessions.enumerated()),id:\.element.id) { index, device in
                            Text("\(index+1) · \(device.name)").tag(Optional(device.id))
                        }
                    }.labelsHidden().frame(maxWidth:260)
                    ExportButton(hub:hub,session:session)
                }
            }
            if let session {
                ScrollView {
                    VStack(spacing:18) {
                        GamepadOverview(session:session)
                        GamepadAxes(session:session)
                        GamepadEffects(session:session,output:session.feedback)
                    }.padding(.bottom,12)
                }.id(session.id)
            } else {
                Spacer()
                Image(systemName:"gamecontroller").font(.system(size:64)).foregroundStyle(.secondary)
                Text(hub.gamepads == 0 ? "等待连接手柄" : "未检测到扩展手柄布局").font(.title2.bold())
                Text("用蓝牙或 USB 连接手柄，按任意键唤醒。多模式手柄请切换到 macOS 兼容模式。")
                Text("一代 Joy-Con 可直接使用侧边栏的专属检测。")
                Button("打开蓝牙设置") {
                    if let url = URL(string:"x-apple.systempreferences:com.apple.BluetoothSettings") { NSWorkspace.shared.open(url) }
                }
                Spacer()
            }
        }.padding(22).frame(maxWidth:1120)
        .onChange(of:selectedID) { _,_ in
            for device in hub.sessions { device.feedback.stop() }
        }
        .onDisappear { session?.feedback.stop() }
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didResignActiveNotification)) { _ in
            session?.feedback.stop()
        }
    }
}

private struct GamepadOverview: View {
    @ObservedObject var session: GamepadSession
    var body: some View {
        VStack(spacing:14) {
            HStack {
                Text(session.device.productCategory).font(.headline)
                Spacer()
                if let battery = session.battery { Text("电量 \(battery)") }
                Text("事件 \(session.rate) 次/秒 · 峰值 \(session.peakRate)").monospacedDigit()
            }
            GamepadDiagram(session:session)
            if !session.touch.isEmpty {
                Text("触摸板 · " + session.touch.map { String(format:"%+.2f  %+.2f",$0.x,$0.y) }.joined(separator:"    /    "))
                    .font(.callout.monospacedDigit())
            }
            HStack {
                Text("按键响应").bold()
                Spacer()
                Text("\(session.tested.count) / \(session.controls.count)")
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:6)) {
                ForEach(session.controls.map { $0.0 },id:\.self) { label in
                    let down = session.pressed.contains(label)
                    Text((session.tested.contains(label) ? "✓ " : "") + label)
                        .font(.callout.bold()).foregroundStyle(down ? Color.black : Color.primary)
                        .frame(maxWidth:.infinity,minHeight:28)
                        .background(down ? Color.yellow : session.tested.contains(label) ? Color.green.opacity(0.18) : Color.secondary.opacity(0.09),in:RoundedRectangle(cornerRadius:6))
                }
            }
            Text("按键按系统映射显示。持续转动摇杆观察事件频率，静止时可为 0；此值不是硬件轮询率。")
                .font(.callout).foregroundStyle(.secondary)
        }.padding(18).background(.background,in:RoundedRectangle(cornerRadius:16))
    }
}

private struct GamepadAxes: View {
    @ObservedObject var session: GamepadSession
    var body: some View {
        VStack(spacing:14) {
            HStack {
                Text("摇杆与扳机").font(.title3.bold())
                Spacer()
                Button(session.until == nil ? "测双摇杆回中 · 3 秒" : "采集中，请松手…") { session.sample() }
                    .disabled(session.until != nil).buttonStyle(.borderedProminent)
            }
            HStack {
                Text("死区预览  \(percent(session.left.deadZone))")
                Slider(value:Binding(get:{ session.left.deadZone },set:{ session.setZone($0) }),in:0...0.3,step:0.01)
            }
            Text("沿边缘缓慢转圈，再松手测回中。死区仅影响下方预览，不修改系统设置或实测值。")
                .font(.callout).foregroundStyle(.secondary)
            HStack(alignment:.top,spacing:18) {
                axis(session.left,side:.left)
                axis(session.right,side:.right)
            }
        }.padding(18).background(.background,in:RoundedRectangle(cornerRadius:16))
    }
    private func axis(_ reading: AxisReading, side: Side) -> some View {
        VStack(spacing:9) {
            Text(side == .left ? "左摇杆" : "右摇杆").font(.headline)
            StickPlot(reading:reading,side:side)
            LabeledContent("系统输入",value:String(format:"%+.2f  %+.2f",reading.position.x,reading.position.y))
            LabeledContent("死区预览",value:String(format:"%+.2f  %+.2f",reading.output.x,reading.output.y))
            AxisSummary(reading:reading)
            if session.until == nil && !reading.samples.isEmpty && reading.center == nil { Text("样本不足，请重测") }
            ProgressView(value:reading.trigger,total:1).tint(side.tint)
            LabeledContent("扳机当前行程",value:percent(reading.trigger))
        }.monospacedDigit().frame(maxWidth:.infinity)
    }
}

struct AxisSummary: View {
    let reading: AxisReading
    var body: some View {
        VStack(spacing:9) {
            LabeledContent("方向覆盖",value:reading.travel.coverage)
            LabeledContent("圆度误差",value:percent(reading.travel.radialError))
            LabeledContent("最大行程",value:percent(reading.travel.maximum))
            LabeledContent("平均偏移",value:percent(reading.center?.mean))
            LabeledContent("最大偏移",value:percent(reading.center?.peak))
            LabeledContent("回中抖动",value:percent(reading.center?.jitter))
            LabeledContent("扳机最大行程",value:percent(reading.peak))
        }
    }
}
