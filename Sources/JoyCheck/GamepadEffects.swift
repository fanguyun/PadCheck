import SwiftUI
import GameController

extension GamepadSession {
    var canVibrate: Bool { device.haptics?.supportedLocalities.isEmpty == false }
    var adaptiveReport: String {
        let prefix = feedback.triggerName + " · "
        switch feedback.resistance {
        case .playing: return prefix + "施加轻阻力中"
        case .waiting: return prefix + "请确认是否有阻力"
        case .felt: return prefix + "已确认有阻力"
        case .absent: return prefix + "未感到阻力"
        default: return feedback.resistance.rawValue
        }
    }
}

struct GamepadEffects: View {
    let session: GamepadSession
    @ObservedObject var output: PadFeedback
    var body: some View {
        if session.canVibrate || session.profile is GCDualSenseGamepad {
            VStack(alignment:.leading,spacing:14) {
                HStack {
                    Text("反馈测试").font(.title3.bold())
                    Spacer()
                    Button("停止") { output.stop() }.disabled(!output.running)
                }
                if session.canVibrate {
                    HStack {
                        Button("短震 · 0.4 秒") { output.vibrate(session.device) }.disabled(output.running)
                        Text(output.buzz.rawValue)
                        Spacer()
                        if output.buzz == .waiting { confirmation(adaptive:false) }
                    }
                }
                if let pad = session.profile as? GCDualSenseGamepad {
                    Text("自适应扳机 · 启动后缓慢按下对应扳机，3 秒后自动解除轻阻力。")
                    HStack {
                        Button("测试 L2") { output.resist(pad,left:true) }.disabled(output.running)
                        Button("测试 R2") { output.resist(pad,left:false) }.disabled(output.running)
                        Text(session.adaptiveReport)
                        Spacer()
                        if output.resistance == .waiting { confirmation(adaptive:true) }
                    }
                }
            }.padding(18).background(.background,in:RoundedRectangle(cornerRadius:16))
        }
    }
    private func confirmation(adaptive: Bool) -> some View {
        HStack {
            Button("有感觉") { session.feedback.confirm(true,adaptive:adaptive) }
            Button("未感觉到") { session.feedback.confirm(false,adaptive:adaptive) }
        }.disabled(session.feedback.running)
    }
}

struct GamepadReport: View {
    let session: GamepadSession
    let date: Date
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Text("PadCheck  /  通用手柄检测报告").font(.largeTitle.bold())
                Spacer()
                Text(date.formatted())
            }
            Text(session.device.productCategory).font(.title2.bold())
            if let battery = session.battery { LabeledContent("电量",value:battery) }
            LabeledContent("按键响应",value:"\(session.tested.count) / \(session.controls.count)")
            let missing = session.controls.map { $0.0 }.filter { !session.tested.contains($0) }
            if !missing.isEmpty { Text("未记录：" + missing.joined(separator:"  ")) }
            LabeledContent("输入变化峰值",value:"\(session.peakRate) 次/秒")
            HStack(spacing:36) {
                VStack { Text("左摇杆 / 左扳机").bold(); AxisSummary(reading:session.left) }
                VStack { Text("右摇杆 / 右扳机").bold(); AxisSummary(reading:session.right) }
            }.padding(18).background(.quaternary,in:RoundedRectangle(cornerRadius:12))
            if session.canVibrate { LabeledContent("震动",value:session.feedback.buzz.rawValue) }
            if !session.touch.isEmpty { LabeledContent("触控坐标",value:session.touched ? "有变化" : "未记录") }
            if session.profile is GCDualSenseGamepad { LabeledContent("最近一次阻力测试",value:session.adaptiveReport) }
            Text("数据来自 macOS 映射，非原始硬件读数。未测不代表故障，事件频率不是硬件轮询率。")
                .foregroundStyle(.secondary)
        }.padding(32).frame(width:860).fixedSize(horizontal:false,vertical:true)
            .background(Color.white).environment(\.colorScheme,.light)
    }
}
