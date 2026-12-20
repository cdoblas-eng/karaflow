// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Required Notice: Copyright (c) 2026 cdoblas-eng
// https://polyformproject.org/licenses/noncommercial/1.0.0

import AppKit
import CoreGraphics

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("Uso: swift render.swift carpeta-de-destino\n".utf8))
    exit(2)
}
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ink: UInt32 = 0x101722
let paper: UInt32 = 0xf7f9ff
let lime: UInt32 = 0xc7f68e
let muted: UInt32 = 0xb0bed6

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
            green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h),
           cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func fill(_ ctx: CGContext, _ path: CGPath, _ hex: UInt32, _ alpha: CGFloat = 1) {
    ctx.addPath(path)
    ctx.setFillColor(color(hex, alpha))
    ctx.fillPath()
}

func outline(_ ctx: CGContext, _ path: CGPath, _ hex: UInt32, _ width: CGFloat,
             _ alpha: CGFloat = 1) {
    ctx.addPath(path)
    ctx.setStrokeColor(color(hex, alpha))
    ctx.setLineWidth(width)
    ctx.strokePath()
}

func line(_ points: [(CGFloat, CGFloat)], closed: Bool = false) -> CGPath {
    let path = CGMutablePath()
    path.move(to: CGPoint(x: points[0].0, y: points[0].1))
    for (x, y) in points.dropFirst() { path.addLine(to: CGPoint(x: x, y: y)) }
    if closed { path.closeSubpath() }
    return path
}

func ellipse(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGPath {
    CGPath(ellipseIn: CGRect(x: x, y: y, width: w, height: h), transform: nil)
}

func png(_ file: String, _ width: Int, _ height: Int, baseWidth: CGFloat, baseHeight: CGFloat,
         draw: (CGContext) -> Void) throws {
    let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                        bytesPerRow: 0, space: space,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x: 0, y: CGFloat(height))
    ctx.scaleBy(x: CGFloat(width) / baseWidth, y: -CGFloat(height) / baseHeight)
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    draw(ctx)
    guard let image = ctx.makeImage(),
          let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
        throw CocoaError(.fileWriteUnknown)
    }
    try data.write(to: output.appendingPathComponent(file))
}

enum Glyph {
    case search, library, home, settings, menu, score, group, bars, video, warning, help
    case microphone, waveform, verses, repeatArrows, shuffle, forward, backward
    case play, pausePlay, list, close, pin, up, down, left, right, enter, undo, sparkle, unlock
}

func glyph(_ ctx: CGContext, _ mark: Glyph, _ tint: UInt32 = paper, _ width: CGFloat = 1.8) {
    func stroke(_ points: [(CGFloat, CGFloat)], closed: Bool = false) {
        outline(ctx, line(points, closed: closed), tint, width)
    }
    func ring(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
        outline(ctx, ellipse(x, y, w, h), tint, width)
    }
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat = 1.4) {
        outline(ctx, rounded(x, y, w, h, radius), tint, width)
    }
    switch mark {
    case .search:
        ring(4, 4, 11, 11); stroke([(14.2, 14.2), (20, 20)])
    case .library:
        ring(4, 4, 16, 16); ring(10, 10, 4, 4); stroke([(14.5, 6), (18, 9.5)])
    case .home:
        stroke([(3, 11), (12, 4), (21, 11)])
        stroke([(5.5, 10), (5.5, 20), (10, 20), (10, 14.5), (14, 14.5), (14, 20), (18.5, 20), (18.5, 10)])
    case .settings:
        for (y, x) in [(6.0, 9.0), (12, 15), (18, 11)] {
            stroke([(4, y), (x - 2, y)])
            stroke([(x + 2, y), (20, y)])
            ring(x - 1.8, y - 1.8, 3.6, 3.6)
        }
    case .menu:
        for x in [6.0, 12, 18] { fill(ctx, ellipse(x - 1.3, 10.7, 2.6, 2.6), tint) }
    case .score:
        box(4, 6, 16, 12)
        stroke([(7, 14), (10, 14), (12, 10), (14, 14), (17, 14)])
    case .group:
        ring(5.5, 5, 5.2, 5.2); ring(14, 6, 4.5, 4.5)
        outline(ctx, rounded(3.2, 13, 10, 6, 2.5), tint, width)
        stroke([(16, 13.5), (19, 13.5), (20.8, 15.5), (20.8, 19), (16, 19)])
    case .bars:
        stroke([(4, 4), (4, 20), (21, 20)])
        stroke([(8, 16), (8, 12)]); stroke([(13, 16), (13, 8)]); stroke([(18, 16), (18, 5)])
    case .video:
        box(3.5, 5, 17, 14)
        fill(ctx, line([(10, 8.5), (15.5, 12), (10, 15.5)], closed: true), tint)
    case .warning:
        outline(ctx, line([(12, 3.5), (21, 19.5), (3, 19.5)], closed: true), tint, width)
        stroke([(12, 9), (12, 13)]); fill(ctx, ellipse(11, 15.5, 2, 2), tint)
    case .help:
        ring(3.5, 3.5, 17, 17)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 9, y: 9.5))
        path.addQuadCurve(to: CGPoint(x: 15, y: 9.5), control: CGPoint(x: 12, y: 4.8))
        path.addQuadCurve(to: CGPoint(x: 12, y: 13), control: CGPoint(x: 16, y: 11.6))
        outline(ctx, path, tint, width)
        fill(ctx, ellipse(11, 15.5, 2, 2), tint)
    case .microphone:
        box(9, 3, 6, 12, 3)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 6, y: 11))
        path.addCurve(to: CGPoint(x: 18, y: 11),
                      control1: CGPoint(x: 6, y: 20), control2: CGPoint(x: 18, y: 20))
        outline(ctx, path, tint, width)
        stroke([(12, 18), (12, 21)]); stroke([(9, 21), (15, 21)])
    case .waveform:
        for (x, h) in [(4.0, 4.0), (8, 8), (12, 15), (16, 10), (20, 5)] {
            stroke([(x, 12 - h / 2), (x, 12 + h / 2)])
        }
    case .verses:
        stroke([(4, 7), (20, 7)]); stroke([(4, 12), (16, 12)]); stroke([(4, 17), (12, 17)])
    case .repeatArrows:
        stroke([(4, 10), (4, 7), (18, 7), (18, 4)]); stroke([(15, 7), (18, 10), (21, 7)])
        stroke([(20, 14), (20, 17), (6, 17), (6, 20)]); stroke([(3, 17), (6, 14), (9, 17)])
    case .shuffle:
        stroke([(4, 6), (8, 6), (16, 18), (20, 18)]); stroke([(17, 15), (20, 18), (17, 21)])
        stroke([(4, 18), (8, 18), (10, 15)]); stroke([(14, 9), (16, 6), (20, 6)])
        stroke([(17, 3), (20, 6), (17, 9)])
    case .forward, .backward:
        if mark == .backward { ctx.translateBy(x: 24, y: 0); ctx.scaleBy(x: -1, y: 1) }
        fill(ctx, line([(5, 5), (15, 12), (5, 19)], closed: true), tint)
        stroke([(18, 6), (18, 18)])
    case .play:
        fill(ctx, line([(8, 5), (19, 12), (8, 19)], closed: true), tint)
    case .pausePlay:
        fill(ctx, line([(3, 6), (11.5, 12), (3, 18)], closed: true), tint)
        stroke([(15, 7), (15, 17)]); stroke([(20, 7), (20, 17)])
    case .list:
        for y in [6.0, 12, 18] {
            fill(ctx, ellipse(3.5, y - 1, 2, 2), tint)
            stroke([(8, y), (20, y)])
        }
    case .close:
        stroke([(6, 6), (18, 18)]); stroke([(18, 6), (6, 18)])
    case .pin:
        stroke([(9, 4), (16, 4), (15, 10), (19, 14), (6, 14), (9, 10)], closed: true)
        stroke([(12, 14), (12, 21)])
    case .up: stroke([(6, 14), (12, 8), (18, 14)])
    case .down: stroke([(6, 10), (12, 16), (18, 10)])
    case .left: stroke([(14, 5), (7, 12), (14, 19)])
    case .right: stroke([(10, 5), (17, 12), (10, 19)])
    case .enter:
        stroke([(19, 6), (19, 14), (5, 14)]); stroke([(9, 10), (5, 14), (9, 18)])
    case .undo:
        stroke([(9, 5), (4, 10), (9, 15)])
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 4, y: 10))
        path.addLine(to: CGPoint(x: 14, y: 10))
        path.addQuadCurve(to: CGPoint(x: 20, y: 18), control: CGPoint(x: 21, y: 10))
        outline(ctx, path, tint, width)
    case .sparkle:
        fill(ctx, line([(12, 2), (14.7, 9.3), (22, 12), (14.7, 14.7),
                        (12, 22), (9.3, 14.7), (2, 12), (9.3, 9.3)], closed: true), tint)
    case .unlock:
        box(6, 10, 12, 10, 2)
        stroke([(9, 10), (9, 6), (11, 4), (15, 4), (17, 6)])
        stroke([(12, 14), (12, 16)])
    }
}

func icon(_ file: String, _ mark: Glyph, ratio: Int = 1, size: Int = 128,
          square: CGFloat = 24, tint: UInt32 = paper, badge: Bool = false) throws {
    try png(file, size * ratio, size, baseWidth: 24 * CGFloat(ratio), baseHeight: 24) { ctx in
        let span = 24 * CGFloat(ratio)
        if badge {
            let frame = rounded(1, 1, span - 2, 22, 4.5)
            fill(ctx, frame, 0x1b2537)
            outline(ctx, frame, 0x94a6c4, 1, 0.65)
        }
        ctx.translateBy(x: (span - square) / 2, y: (24 - square) / 2)
        ctx.scaleBy(x: square / 24, y: square / 24)
        glyph(ctx, mark, tint)
    }
}

let symbols: [(String, Glyph)] = [
    ("cd", .library), ("error", .warning), ("main", .home), ("options", .settings),
    ("party", .group), ("question", .help), ("score", .score), ("stats", .bars),
    ("video", .video), ("song_calcmedley", .shuffle), ("song_duet", .group),
    ("song_medley", .list), ("song_menu", .menu), ("song_rap", .microphone),
    ("song_rap_to_freestyle", .unlock), ("song_search", .search), ("song_video", .video)
]
for (name, mark) in symbols { try icon("[icon]\(name).png", mark, square: 21, badge: true) }

let deck: [(String, Glyph)] = [
    ("close", .close), ("lyric", .verses), ("options", .settings), ("pin", .pin),
    ("random", .shuffle), ("repeat", .repeatArrows), ("songlistdown", .down), ("songlistup", .up),
    ("songmenunext", .forward), ("songmenuplaylist", .list), ("songmenuplaypause", .pausePlay),
    ("songmenuprevious", .backward)
]
for (name, mark) in deck {
    // The full-width list controls use a shorter, wider canvas than transport controls.
    let ratio = name.hasPrefix("songlist") ? 16 : 2
    try icon("[jukebox]\(name).png", mark, ratio: ratio, size: ratio == 16 ? 64 : 96, badge: true)
}

let editor: [(String, Glyph)] = [
    ("freestyle", .waveform), ("gold", .sparkle), ("next-seq", .forward),
    ("play-note", .microphone), ("play-with-note", .pausePlay), ("play", .play),
    ("previous-seq", .backward), ("undo", .undo)
]
for (name, mark) in editor {
    try icon("[editsub]\(name).png", mark, tint: name == "gold" ? 0xffd675 : paper, badge: true)
}

for (name, mark) in [("left", Glyph.left), ("right", .right)] {
    try png("[interface]select_arrow_\(name).png", 64, 128, baseWidth: 24, baseHeight: 48) { ctx in
        ctx.translateBy(x: 0, y: 12)
        glyph(ctx, mark)
    }
}
for pressed in [false, true] {
    try png("[interface]cursor\(pressed ? "_pressed" : "").png", 128, 128, baseWidth: 32, baseHeight: 32) { ctx in
        let pointer = line([(1.2, 1.2), (26, 13), (16.5, 15.4), (21, 24.5),
                            (16.2, 27), (11.9, 17.8), (6.6, 24)], closed: true)
        fill(ctx, pointer, pressed ? lime : paper)
        outline(ctx, pointer, ink, 2)
    }
}

func keyLabel(_ text: String, on ctx: CGContext) {
    ctx.saveGState()
    ctx.translateBy(x: 0, y: 24)
    ctx.scaleBy(x: 1, y: -1)
    let style: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedSystemFont(ofSize: text.count > 2 ? 7.5 : 10, weight: .semibold),
        .foregroundColor: NSColor(cgColor: color(paper))!
    ]
    let styled = NSAttributedString(string: text, attributes: style)
    let size = styled.size()
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    styled.draw(at: CGPoint(x: (24 - size.width) / 2, y: (24 - size.height) / 2))
    NSGraphicsContext.restoreGraphicsState()
    ctx.restoreGState()
}

let keys = ["13": "1–3", "alt": "Alt", "az": "A–Z", "c": "C", "del": "Supr", "esc": "Esc",
            "ins": "Ins", "j": "J", "m": "M", "p": "P"]
for (file, label) in keys {
    try png("[button]\(file).png", 128, 120, baseWidth: 24, baseHeight: 24) { ctx in
        let frame = rounded(1.2, 1.6, 21.6, 20, 4)
        fill(ctx, frame, 0x1b2537)
        outline(ctx, frame, 0xa2b4d2, 0.9)
        keyLabel(label, on: ctx)
    }
}
try icon("[button]enter.png", .enter, badge: true)
try png("[button]navi.png", 256, 240, baseWidth: 32, baseHeight: 30) { ctx in
    let frame = rounded(1.5, 1.5, 29, 27, 4)
    fill(ctx, frame, 0x1b2537)
    outline(ctx, frame, 0xa2b4d2, 0.9)
    for (x, y, mark) in [(12.0, 3.0, Glyph.up), (12, 18, .down), (4, 10.5, .left), (20, 10.5, .right)] {
        ctx.saveGState()
        ctx.translateBy(x: x, y: y)
        ctx.scaleBy(x: 1 / 3, y: 1 / 3)
        glyph(ctx, mark, paper, 3.2)
        ctx.restoreGState()
    }
}

for (file, mark) in [("[main]songCover.png", Glyph.waveform), ("[name]noavatar.png", .group)] {
    try png(file, 512, 512, baseWidth: 120, baseHeight: 120) { ctx in
        let frame = rounded(2, 2, 116, 116, 14)
        fill(ctx, frame, 0x1b2537)
        outline(ctx, frame, 0x455572, 1.4)
        outline(ctx, ellipse(26, 26, 68, 68), 0x455572, 1.5)
        ctx.translateBy(x: 35, y: 35)
        ctx.scaleBy(x: 50 / 24, y: 50 / 24)
        glyph(ctx, mark, lime)
    }
}

// USDX recolors these textures to the player's hue. Use saturated bases and
// maintain distinct filled, guide, and glow sprites with seamless cap joins.
for family in ["sing", "rap"] {
    for state in ["", "Plain", "Bg"] {
        for piece in ["Left", "Mid", "Right"] {
            let noteWidth = piece == "Mid" ? 48 : 24
            try png("[\(family)]notes\(state)\(piece).png", noteWidth * 4, 192,
                    baseWidth: CGFloat(noteWidth), baseHeight: 48) { ctx in
                let glow = state == "Bg"
                let edge: CGFloat = glow ? 6 : 8
                let start: CGFloat = piece == "Left" ? 0 : -14
                let end = CGFloat(noteWidth) + (piece == "Right" ? 0 : 14)
                let shape = rounded(start, edge, end - start, 48 - 2 * edge, family == "rap" ? 4 : 11)
                if glow {
                    fill(ctx, shape, 0x439bea, 0.14)
                } else if state == "Plain" {
                    fill(ctx, shape, 0x58abf5, 0.31)
                    outline(ctx, shape, 0x76bdff, 3.2, 0.95)
                } else {
                    fill(ctx, shape, 0x76bdff)
                    if family == "rap" && piece == "Mid" {
                        ctx.saveGState()
                        ctx.addPath(shape)
                        ctx.clip()
                        for x in stride(from: -8.0, through: 48, by: 12) {
                            outline(ctx, line([(x, 40), (x + 12, 8)]), 0x4388c9, 3)
                        }
                        ctx.restoreGState()
                    }
                }
            }
        }
    }
}

try png("[sing]LyricsBall.png", 96, 96, baseWidth: 24, baseHeight: 24) { ctx in
    fill(ctx, ellipse(2, 2, 20, 20), lime)
    outline(ctx, ellipse(2, 2, 20, 20), ink, 1.6)
    fill(ctx, ellipse(9, 9, 6, 6), ink)
}
try png("[sing]pause.png", 1600, 1200, baseWidth: 800, baseHeight: 600) { ctx in
    ctx.setFillColor(color(ink, 0.67))
    ctx.fill(CGRect(x: 0, y: 0, width: 800, height: 600))
    fill(ctx, rounded(346, 246, 108, 108, 22), 0x1b2537)
    outline(ctx, rounded(346, 246, 108, 108, 22), muted, 1.4)
    for x in [376.0, 408] { fill(ctx, rounded(x, 271, 16, 58, 4), lime) }
}

// The particle renderer selects one of 16 equal cells along the horizontal strip.
for (name, tint) in [("goldenNoteStar", UInt32(0xffd675)), ("perfectNoteStar", UInt32(0xd1ffa0))] {
    try png("[effect]\(name).png", 2048, 128, baseWidth: 384, baseHeight: 24) { ctx in
        for frame in 0..<16 {
            let wave = CGFloat(sin(Double(frame) * .pi / 15))
            ctx.saveGState()
            ctx.translateBy(x: CGFloat(frame * 24 + 12), y: 12)
            ctx.rotate(by: CGFloat(frame) * .pi / 96)
            let size = 0.46 + 0.46 * wave
            ctx.scaleBy(x: size, y: size)
            ctx.translateBy(x: -12, y: -12)
            glyph(ctx, .sparkle, tint)
            fill(ctx, ellipse(10, 10, 4, 4), paper)
            ctx.restoreGState()
        }
    }
}

// The roulette draws this transparent layer over its cover, with the
// controls in the exposed margin on each side.
try png("[main]songSelection1.png", 976, 800, baseWidth: 244, baseHeight: 200) { ctx in
    for (x, mark) in [(0.8, Glyph.left), (225.2, .right)] {
        let frame = rounded(x, 101, 18, 19, 3.6)
        fill(ctx, frame, 0x131d30)
        outline(ctx, frame, 0x80a1c9, 0.8)
        ctx.saveGState()
        ctx.translateBy(x: x + 1.5, y: 102.75)
        ctx.scaleBy(x: 0.65, y: 0.65)
        glyph(ctx, mark, paper, 2.5)
        ctx.restoreGState()
    }
}

func panel(_ file: String, _ w: Int, _ h: Int, _ scale: Int,
           fillColor: UInt32, edge: UInt32, radius: CGFloat, accent: Bool = false) throws {
    try png(file, w * scale, h * scale, baseWidth: CGFloat(w), baseHeight: CGFloat(h)) { ctx in
        let frame = rounded(0.75, 0.75, CGFloat(w) - 1.5, CGFloat(h) - 1.5, radius)
        fill(ctx, frame, fillColor)
        outline(ctx, frame, edge, 1)
        if accent {
            fill(ctx, rounded(5, 5, 2.4, CGFloat(h) - 10, 1.2), lime)
        }
    }
}

try panel("[main]songSelection2.png", 200, 160, 4,
          fillColor: 0x1b2537, edge: 0x455572, radius: 5)
try panel("[main]songSelection3.png", 200, 160, 4,
          fillColor: 0x242f42, edge: 0x586783, radius: 5)
try panel("[main]songSelection4.png", 230, 40, 4,
          fillColor: 0x152033, edge: 0x455572, radius: 4)
try panel("[main]songSelection5.png", 230, 40, 4,
          fillColor: 0x2a4357, edge: 0x90adcb, radius: 4, accent: true)
try panel("[interface]selectbg_search.png", 254, 30, 4,
          fillColor: 0x171f2d, edge: 0x8194b4, radius: 4)
for suffix in ["", "2", "3"] {
    try panel("[song]duetsinger\(suffix).png", 154, 30, 4,
              fillColor: 0x848484, edge: 0xc3c3c3, radius: 4)
}
for (state, tone) in [("active", UInt32(0xbcd8ff)), ("inactive", UInt32(0x5a6f8e))] {
    try panel("[sing.player]lyric_\(state).png", 32, 30, 4,
              fillColor: tone, edge: paper, radius: 5)
}

// Flat reaction faces for the eight native score bands, from a tentative
// expression to a star-eyed smile. The file names match the skin rating slots.
let reactionColors: [UInt32] = [0x9cadc6, 0x9dc4e7, 0xb5c9f8, 0xa6e4cf,
                                0xc7f68e, 0xffdf83, 0xffc2a3, 0xf0b6ff]
for (rating, tone) in reactionColors.enumerated() {
    try png("[score]rating_\(rating).png", 384, 384, baseWidth: 48, baseHeight: 48) { ctx in
        let outer = ellipse(2, 2, 44, 44)
        fill(ctx, outer, tone, 0.19)
        outline(ctx, outer, tone, 1, 0.64)
        fill(ctx, ellipse(6, 6, 36, 36), tone)

        for x in [17.5, 30.5] {
            if rating >= 6 {
                ctx.saveGState()
                ctx.translateBy(x: x - 5, y: 14.5)
                ctx.scaleBy(x: 10 / 24, y: 10 / 24)
                glyph(ctx, .sparkle, ink)
                ctx.restoreGState()
            } else if rating >= 4 {
                let eye = CGMutablePath()
                eye.move(to: CGPoint(x: x - 2.8, y: 20.5))
                eye.addQuadCurve(to: CGPoint(x: x + 2.8, y: 20.5), control: CGPoint(x: x, y: 15.3))
                outline(ctx, eye, ink, 2)
            } else {
                fill(ctx, ellipse(x - 1.65, 17.4, 3.3, 4.3), ink)
            }
        }

        let mouth = CGMutablePath()
        let depth: CGFloat = [-3, -1, 1, 5, 9, 14, 17, 20][rating]
        mouth.move(to: CGPoint(x: 15, y: 27))
        mouth.addQuadCurve(to: CGPoint(x: 33, y: 27), control: CGPoint(x: 24, y: 27 + depth))
        if rating >= 5 {
            mouth.closeSubpath()
            fill(ctx, mouth, ink)
        } else {
            outline(ctx, mouth, ink, 2.2)
        }
    }
}

// Neutral fills keep the theme's control tint and contrast on legacy screens.
try panel("[main]button.png", 150, 50, 4,
          fillColor: 0xe9e9e9, edge: 0xbfc6d1, radius: 11)
try panel("[main]mainBar.png", 117, 29, 4,
          fillColor: 0xd7d7d7, edge: 0xafb8c5, radius: 7)
try panel("[main]selectbg.png", 400, 40, 4,
          fillColor: 0xe9e9e9, edge: 0xbfc6d1, radius: 9)
for (name, height) in [("dialog_background", 200), ("dialog_background2", 200),
                       ("dialog_backgroundtop", 200), ("dialog_backgroundtop2", 160)] {
    try panel("[interface]\(name).png", 400, height, 2,
              fillColor: 0x171f2d, edge: 0x48576c, radius: 15)
}
