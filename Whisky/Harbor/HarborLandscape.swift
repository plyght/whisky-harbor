// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// An offline panorama, drawn only when the banner changes size.
struct HarborLandscape: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let rect = CGRect(origin: .zero, size: size)
            let glow = CGPoint(x: w * 0.76, y: h * 0.47)
            context.fill(Path(rect), with: .radialGradient(
                Gradient(colors: [Color(red: 1, green: 0.77, blue: 0.42),
                                  Color(red: 0.94, green: 0.44, blue: 0.29),
                                  Color(red: 0.39, green: 0.29, blue: 0.48),
                                  Color(red: 0.09, green: 0.12, blue: 0.23)]),
                center: glow, startRadius: 0, endRadius: h * 1.2
            ))
            let radius = h * 0.205
            context.fill(Path(ellipseIn: CGRect(x: glow.x - radius, y: glow.y - radius,
                                                width: 2 * radius, height: 2 * radius)),
                         with: .color(Color(red: 1, green: 0.91, blue: 0.68)))
            let ridges: [[CGFloat]] = [
                [0.27, 0.4, 0.51, 0.38, 0.48, 0.36, 0.49, 0.58, 0.52, 0.65, 0.6, 0.46, 0.43],
                [0.46, 0.54, 0.68, 0.54, 0.49, 0.58, 0.54, 0.65, 0.69, 0.73, 0.56, 0.51, 0.37],
                [0.47, 0.32, 0.48, 0.44, 0.55, 0.68, 0.66, 0.74, 0.81, 0.78, 0.72, 0.56, 0.46],
                [0.54, 0.55, 0.62, 0.56, 0.62, 0.72, 0.79, 0.84, 0.89, 0.93, 0.86, 0.74, 0.64]
            ]
            let tones = [Color(red: 0.70, green: 0.35, blue: 0.37), Color(red: 0.42, green: 0.24, blue: 0.35),
                         Color(red: 0.20, green: 0.17, blue: 0.29), Color(red: 0.07, green: 0.1, blue: 0.18)]
            for (index, heights) in ridges.enumerated() {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: h))
                for i in 0...480 {
                    let section = min(i / 40, 11)
                    let t = CGFloat(i - section * 40) / 40
                    let y = heights[section] * (1 - t) + heights[section + 1] * t
                    let noise = sin(CGFloat(i * 23 + index)) * 0.007 + cos(CGFloat(i + index)) * 0.006
                    let x = CGFloat(i) * w / 480
                    path.addLine(to: CGPoint(x: x, y: h * (y + noise)))
                    if index >= 2 && i.isMultiple(of: 2) {
                        let scale = index == 3 ? 0.065 : 0.024
                        let tree = CGFloat(scale) * (1.2 + sin(CGFloat(i * 47))) * h
                        path.addLine(to: CGPoint(x: x + 1, y: y * h - tree))
                        path.addLine(to: CGPoint(x: x + 3, y: y * h))
                    }
                }
                path.addLine(to: CGPoint(x: w, y: h))
                path.closeSubpath()
                context.fill(path, with: .color(tones[index]))
            }
        }
        .overlay(LinearGradient(colors: [.black.opacity(0.8), .black.opacity(0.53), .clear],
                                startPoint: .leading, endPoint: UnitPoint(x: 0.8, y: 0.5)))
        .accessibilityHidden(true)
    }
}
