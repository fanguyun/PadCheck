import SwiftUI

extension PadData {
    var buzzText: String { buzz == .idle ? buzz.rawValue : pattern.rawValue + " · " + buzz.rawValue }
    var recorded: Int {
        [tested.count == side.keys.count, travel.radialError != nil, center != nil,
         !sensors.history.isEmpty, buzz == .felt || buzz == .absent, side == .right && tagDetected]
            .filter { $0 }.count
    }
    var total: Int { side == .right ? 6 : 5 }
    var identity: String {
        guard let deviceType else { return "设备信息不足" }
        guard deviceType == (side == .left ? 1 : 2) else { return "左右型号与标识不符，请复核" }
        guard hasScale, sensors.calibrated else { return "型号匹配，校准信息不完整" }
        return "型号匹配，已读取两项校准"
    }
    var motionText: String {
        if hasMotion { return String(format:"有数据 · 峰值 %.0f °/s",sensors.peak) }
        return sensors.history.isEmpty ? "未收到" : "已中断"
    }
}

struct Overview: View {
    let state: PadData
    var body: some View {
        VStack(spacing:12) {
            Controller(state:state).scaleEffect(0.65).frame(height:190).opacity(state.live ? 1 : 0.35)
            HStack {
                Text(state.connection).font(.headline)
                Spacer()
                Text("已记录 \(state.recorded) / \(state.total) 项").monospacedDigit()
            }
            ProgressView(value:Double(state.recorded),total:Double(state.total)).tint(state.side.tint)
            LabeledContent("按键响应",value:"\(state.tested.count) / \(state.side.keys.count)")
            LabeledContent("转圈方向",value:state.travel.coverage)
            LabeledContent("平均回中偏移",value:percent(state.center?.mean))
            LabeledContent("六轴",value:state.motionText)
            LabeledContent("震动",value:state.buzzText)
            LabeledContent("NFC",value:state.side == .left ? "不适用" : state.nfc)
            if state.connected { Text(state.identity).foregroundStyle(.secondary) }
            if state.buzz == .absent { Text("未感到震动，建议换模式复测").foregroundStyle(.orange) }
            if let mean = state.center?.mean, mean > 0.08 { Text("回中偏移较大，请复测").foregroundStyle(.orange) }
        }.monospacedDigit()
    }
}

struct CenterRows: View {
    let state: PadData
    var body: some View {
        VStack(spacing:10) {
            if state.sampleFailed { Text("有效样本不足，请重试").foregroundStyle(.orange) }
            if state.samplingUntil != nil { Text("正在采集，请勿触碰摇杆") }
            LabeledContent("平均偏移",value:percent(state.center?.mean))
            LabeledContent("最大偏移",value:percent(state.center?.peak))
            LabeledContent("回中抖动（越低越稳）",value:percent(state.center?.jitter))
            if let mean = state.center?.mean, mean > 0.08 {
                Text("平均偏移超过 8% 参考线，请松手复测。") .foregroundStyle(.orange)
            }
        }.monospacedDigit()
    }
}

struct Trace: View {
    let values: [Vector]
    let limit: Double
    var body: some View {
        Canvas { context, size in
            let mid = size.height / 2
            var baseline = Path()
            baseline.move(to:CGPoint(x:0,y:mid))
            baseline.addLine(to:CGPoint(x:size.width,y:mid))
            context.stroke(baseline,with:.color(.secondary.opacity(0.4)))
            let colors: [Color] = [.red,.green,.blue]
            for axis in 0..<3 {
                var trace = Path()
                for (index, vector) in values.enumerated() {
                    let fraction = CGFloat(180 - values.count + index) / 179
                    let height = CGFloat(min(1,max(-1,vector[axis] / limit)))
                    let point = CGPoint(x:size.width * fraction,y:mid * (1 - height))
                    if index == 0 { trace.move(to:point) } else { trace.addLine(to:point) }
                }
                context.stroke(trace,with:.color(colors[axis]),lineWidth:1.4)
            }
        }.frame(height:60).background(.quaternary,in:RoundedRectangle(cornerRadius:6))
    }
}
