import SwiftUI

// DayTradeHelper.swift
// Simple SwiftUI iOS app for beginner-friendly intraday rules
// - Start capital (default ¥10,000)
// - Enter buy price, set TP/SL percent (defaults: TP +1~2%, SL -1%)
// - Calculates target prices, shares you can buy, and potential P/L
// - Quick presets for common setups and a suggestions panel
// Requires iOS 16+ / Xcode 14+

struct ContentView: View {
    @AppStorage("startCapital") private var startCapital: Double = 10000
    @AppStorage("buyPrice") private var buyPrice: Double = 960
    @AppStorage("tpPercent") private var tpPercent: Double = 1.0
    @AppStorage("slPercent") private var slPercent: Double = 1.0
    @AppStorage("maxTradesPerDay") private var maxTradesPerDay: Int = 1
    @AppStorage("selectedPreset") private var selectedPreset: Int = 0

    @State private var showAdvanced = false
    @State private var showAbout = false

    private let presets: [(name: String, tp: Double, sl: Double)] = [
        ("Beginner (Stable)", 1.0, 1.0),
        ("Aggressive", 2.0, 1.5),
        ("Scalp", 0.5, 0.5),
        ("Swing-ish", 5.0, 5.0)
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("アカウント設定")) {
                    HStack {
                        Text("開始資金")
                        Spacer()
                        TextField("¥", value: $startCapital, format: .currency(code: "JPY"))
                            .multilineTextAlignment(.trailing)
                            .keyboardType(.decimalPad)
                            .frame(width: 140)
                    }

                    Picker("1日の最大トレード回数", selection: $maxTradesPerDay) {
                        ForEach(1...5, id: \ .self) { i in
                            Text("\(i) 回")
                        }
                    }
                }

                Section(header: Text("トレード設定")) {
                    HStack {
                        Text("買値 (¥)")
                        Spacer()
                        TextField("Buy Price", value: $buyPrice, format: .number)
                            .multilineTextAlignment(.trailing)
                            .keyboardType(.decimalPad)
                            .frame(width: 120)
                    }

                    Picker("プリセット", selection: $selectedPreset) {
                        ForEach(Array(presets.enumerated()), id: \ .offset) { idx, item in
                            Text(item.name).tag(idx)
                        }
                    }
                    .onChange(of: selectedPreset) { old, new in
                        let p = presets[new]
                        tpPercent = p.tp
                        slPercent = p.sl
                    }

                    HStack {
                        Text("利確 (%)")
                        Spacer()
                        Stepper(value: $tpPercent, in: 0.1...10.0, step: 0.1) {
                            Text(String(format: "%.1f%%", tpPercent))
                        }
                        .frame(width: 200)
                    }

                    HStack {
                        Text("損切り (%)")
                        Spacer()
                        Stepper(value: $slPercent, in: 0.1...10.0, step: 0.1) {
                            Text(String(format: "%.1f%%", slPercent))
                        }
                        .frame(width: 200)
                    }

                    Toggle("高度表示（P/Lや株数）", isOn: $showAdvanced)
                }

                Section(header: Text("自動計算結果")) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("利確ライン")
                            Spacer()
                            Text("¥\(formatted(tpPrice))")
                                .bold()
                        }
                        HStack {
                            Text("損切りライン")
                            Spacer()
                            Text("¥\(formatted(slPrice))")
                                .bold()
                        }

                        Divider()

                        HStack {
                            Text("買付可能株数")
                            Spacer()
                            Text("\(Int(shares)) 株")
                                .bold()
                        }

                        if showAdvanced {
                            HStack {
                                Text("1回あたりリスク（¥）")
                                Spacer()
                                Text("¥\(formatted(riskYenPerTrade))")
                                    .bold()
                            }

                            HStack {
                                Text("想定利益（¥） @TP")
                                Spacer()
                                Text("¥\(formatted(profitYenPerTrade))")
                                    .bold()
                            }

                            HStack {
                                Text("期待損益比 (Profit / Risk)")
                                Spacer()
                                Text(String(format: "%.2f", profitYenPerTrade / max(riskYenPerTrade, 0.0001)))
                                    .bold()
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section(header: Text("チェックリスト / トレードルール")) {
                    Text("• 取引時間: まずは 10:00–11:00 に集中")
                    Text("• 銘柄: 300–800円台、出来高が多いものを選ぶ")
                    Text("• 損切り: -\(String(format: "%.1f", slPercent))%")
                    Text("• 利確: +\(String(format: "%.1f", tpPercent))%")
                    Text("• 1日1回を目安に、最大 \(maxTradesPerDay) 回まで")
                }

                Section(header: Text("プリセット例")) {
                    ForEach(presets, id: \ .name) { p in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(p.name).bold()
                                Text("TP: +\(String(format: "%.1f", p.tp))% SL: -\(String(format: "%.1f", p.sl))%")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Button("使う") {
                                tpPercent = p.tp
                                slPercent = p.sl
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }

                Section(header: Text("操作")) {
                    HStack {
                        Button(action: copyChecklist) {
                            Label("チェックリストをコピー", systemImage: "doc.on.doc")
                        }
                        Spacer()
                        Button("リセット") {
                            resetDefaults()
                        }
                        .tint(.red)
                    }
                }
            }
            .navigationTitle("DayTrade Helper")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showAbout.toggle() } label: {
                        Image(systemName: "info.circle")
                    }
                }
            }
            .sheet(isPresented: $showAbout) {
                AboutView()
            }
        }
    }

    // MARK: - Calculations
    private var tpPrice: Double {
        buyPrice * (1 + tpPercent / 100)
    }

    private var slPrice: Double {
        buyPrice * (1 - slPercent / 100)
    }

    private var shares: Double {
        // Buy whole shares using startCapital, rounded down
        let s = floor(startCapital / buyPrice)
        return max(s, 0)
    }

    private var riskYenPerTrade: Double {
        // Risk per share * shares
        let perShareRisk = buyPrice - slPrice
        return perShareRisk * shares
    }

    private var profitYenPerTrade: Double {
        let perShareProfit = tpPrice - buyPrice
        return perShareProfit * shares
    }

    // MARK: - Helpers
    private func formatted(_ v: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: v)) ?? "0"
    }

    private func resetDefaults() {
        startCapital = 10000
        buyPrice = 960
        tpPercent = 1.0
        slPercent = 1.0
        maxTradesPerDay = 1
        selectedPreset = 0
    }

    private func copyChecklist() {
        let checklist = "DayTrade Checklist:\n- Time: 10:00–11:00\n- Price: ¥\(formatted(buyPrice))\n- TP: +\(String(format: "%.1f", tpPercent))% (¥\(formatted(tpPrice)))\n- SL: -\(String(format: "%.1f", slPercent))% (¥\(formatted(slPrice)))\n- Shares: \(Int(shares))\n- Risk per trade: ¥\(formatted(riskYenPerTrade))\n- Expected profit: ¥\(formatted(profitYenPerTrade))"
        UIPasteboard.general.string = checklist
    }
}

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("DayTrade Helper")
                    .font(.title)
                    .bold()
                Text("初心者向けデイトレ補助アプリ。1万円スタートを想定したデフォルト設定が入っています。利確・損切りライン、買付株数などを自動計算します。")
                Divider()
                Text("使い方")
                    .font(.headline)
                Text("1) 開始資金と買値を入力\n2) プリセットまたは利確/損切りを調整\n3) 自動計算された利確/損切りラインと株数を確認\n4) 取引時は本アプリの数値を参考に、必ず自己判断で実行してください。")
                Spacer()
                Text("免責: 本アプリは学習・補助ツールです。実際の取引は自己責任で行ってください。")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            .padding()
            .navigationTitle("About")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("閉じる") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// UIApplication helper to dismiss keyboard in SwiftUI
extension UIApplication {
    func dismissKeyboard() {
        sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

// Preview
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
