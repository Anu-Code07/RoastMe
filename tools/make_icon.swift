// Renders the 1024×1024 app icon: comic-sticker flaming microphone on acid yellow.
// Run: swift tools/make_icon.swift RoastMe/Assets.xcassets/AppIcon.appiconset/icon.png
import AppKit
import SwiftUI

let red = Color(red: 1, green: 0.176, blue: 0.333)
let acid = Color(red: 0.91, green: 1, blue: 0)
let ink = Color.black

/// Thick comic outline: stamp the shape in ink around itself.
struct Outlined<S: View>: View {
    let width: CGFloat
    @ViewBuilder let shape: () -> S
    var body: some View {
        ZStack {
            ForEach(0..<16, id: \.self) { i in
                let a = Double(i) / 16 * 2 * .pi
                shape().foregroundStyle(ink).offset(x: cos(a) * width, y: sin(a) * width)
            }
            shape()
        }
    }
}

struct Icon: View {
    var body: some View {
        ZStack {
            acid
            // Halftone dots
            Canvas { ctx, size in
                for x in stride(from: 0.0, through: size.width, by: 34) {
                    for y in stride(from: 0.0, through: size.height, by: 34) {
                        let d = hypot(x - 512, y - 512) / 724 * 14 + 2
                        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)), with: .color(.black.opacity(0.13)))
                    }
                }
            }
            // Action lines
            ForEach(0..<12, id: \.self) { i in
                Capsule().fill(ink).frame(width: 18, height: 90)
                    .offset(y: -420).rotationEffect(.degrees(Double(i) * 30 + 15))
            }
            ZStack {
                // Flame bursting out of the mic
                Outlined(width: 16) {
                    Image(systemName: "flame.fill").resizable().scaledToFit().frame(width: 360, height: 440)
                }
                .foregroundStyle(LinearGradient(colors: [acid, .orange, red], startPoint: .top, endPoint: .bottom))
                .offset(y: -190)
                // Mic head
                Outlined(width: 16) {
                    Capsule().frame(width: 270, height: 330)
                }
                .foregroundStyle(red)
                .offset(y: 20)
                // Grille stripes
                VStack(spacing: 26) {
                    ForEach(0..<4, id: \.self) { _ in Capsule().fill(ink.opacity(0.85)).frame(width: 200, height: 18) }
                }
                .offset(y: 30)
                // Shine
                Capsule().fill(.white.opacity(0.85)).frame(width: 34, height: 120).offset(x: -80, y: -30)
                // Handle
                Outlined(width: 16) {
                    RoundedRectangle(cornerRadius: 30).frame(width: 120, height: 230)
                }
                .foregroundStyle(Color(white: 0.12))
                .offset(y: 300)
            }
            .rotationEffect(.degrees(-14))
            .scaleEffect(0.86)
            .background(
                // Hard sticker shadow
                Capsule().fill(.black.opacity(0.22)).frame(width: 260, height: 70).blur(radius: 4).offset(x: 40, y: 450)
            )
            .offset(y: 10)
        }
        .frame(width: 1024, height: 1024)
    }
}

MainActor.assumeIsolated {
    let renderer = ImageRenderer(content: Icon())
    renderer.scale = 1
    guard let cg = renderer.cgImage else { fatalError("render failed") }
    let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!
    try! png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
    print("wrote \(CommandLine.arguments[1])")
}
