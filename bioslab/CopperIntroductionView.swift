import SwiftUI

struct CopperIntroductionView: View {
    let finish: () -> Void
    @State private var stage = CopperLesson.build
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var headlineSize = 46.0

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                CopperWordmark()
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                Spacer(minLength: 10)
                Button("Skip", action: finish)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CopperInk.silver)
                    .padding(.horizontal, 13)
                    .frame(minHeight: 44)
                    .background(CopperInk.panel, in: Capsule())
                    .overlay { Capsule().strokeBorder(CopperInk.border.opacity(0.75)).allowsHitTesting(false) }
            }
            .padding(.horizontal, CopperMeasure.gutter)
            .padding(.top, 4)
            .padding(.bottom, 8)
            .frame(maxWidth: 560)

            if reduceMotion {
                lessonPage(stage)
            } else {
                TabView(selection: $stage) {
                    ForEach(CopperLesson.allCases) { lesson in
                        lessonPage(lesson).tag(lesson)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }

            navigation
                .padding(.horizontal, CopperMeasure.gutter)
                .padding(.top, 14)
                .padding(.bottom, 10)
                .frame(maxWidth: 560)
        }
        .background(CopperBackdrop(accent: stage.accent))
    }

    private func lessonPage(_ lesson: CopperLesson) -> some View {
        GeometryReader { viewport in
            let illustrationHeight = dynamicTypeSize.isAccessibilitySize ? 190 :
                min(320, max(188, viewport.size.height * 0.53))
            ScrollView {
                VStack(alignment: .leading, spacing: 23) {
                    if dynamicTypeSize.isAccessibilitySize {
                        lessonCopy(lesson)
                    }
                    CopperLessonIllustration(lesson: lesson)
                        .frame(height: illustrationHeight)
                    if !dynamicTypeSize.isAccessibilitySize {
                        lessonCopy(lesson)
                    }
                }
                .padding(.horizontal, CopperMeasure.gutter)
                .padding(.vertical, 8)
                .frame(maxWidth: 560)
                .frame(minHeight: viewport.size.height)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private func lessonCopy(_ lesson: CopperLesson) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(lesson.section, systemImage: lesson.symbol)
                .font(.system(.caption, design: .monospaced, weight: .semibold))
                .tracking(1.7)
                .foregroundStyle(lesson.accent)
                .accessibilityHidden(true)
            Text(lesson.title)
                .font(.system(size: headlineSize, weight: .heavy))
                .tracking(-headlineSize * 0.047)
                .foregroundStyle(CopperInk.chalk)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(lesson.detail)
                .font(.body)
                .foregroundStyle(CopperInk.silver)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var navigation: some View {
        VStack(spacing: 14) {
            HStack(spacing: 9) {
                ForEach(CopperLesson.allCases) { lesson in
                    Capsule()
                        .fill(lesson.rawValue <= stage.rawValue ? stage.accent : CopperInk.border)
                        .opacity(lesson.rawValue < stage.rawValue ? 0.45 : 1)
                        .frame(height: 3)
                }
                Text("\(stage.rawValue + 1) / \(CopperLesson.allCases.count)")
                    .font(.system(.caption2, design: .monospaced, weight: .semibold))
                    .foregroundStyle(CopperInk.mist)
                    .padding(.leading, 3)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Step \(stage.rawValue + 1) of \(CopperLesson.allCases.count)")

            HStack(spacing: 10) {
                if stage != .build {
                    Button {
                        move(by: -1)
                    } label: {
                        Image(systemName: "arrow.left")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(CopperInk.chalk)
                            .frame(width: 50, height: 50)
                            .background(CopperInk.elevated, in: RoundedRectangle(cornerRadius: CopperMeasure.controlRadius))
                            .overlay {
                                RoundedRectangle(cornerRadius: CopperMeasure.controlRadius)
                                    .strokeBorder(CopperInk.border)
                                    .allowsHitTesting(false)
                            }
                    }
                    .accessibilityLabel("Back")
                }
                Button {
                    if stage == .lab {
                        finish()
                    } else {
                        move(by: 1)
                    }
                } label: {
                    HStack(spacing: 8) {
                        Text(stage == .lab ? "Open build bench" : "Next")
                        Image(systemName: "arrow.right")
                            .accessibilityHidden(true)
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(CopperPrimary(fill: stage.accent))
            }
        }
        .background {
            LinearGradient(colors: [.clear, CopperInk.midnight.opacity(0.93), CopperInk.midnight],
                           startPoint: .top, endPoint: .bottom)
                .padding(.top, -14)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
    }

    private func move(by offset: Int) {
        guard let next = CopperLesson(rawValue: stage.rawValue + offset) else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.24)) { stage = next }
    }
}

enum CopperLesson: Int, CaseIterable, Identifiable {
    case build, firmware, lab

    var id: Self { self }

    var section: String {
        switch self {
        case .build: "BUILD BENCH"
        case .firmware: "VIRTUAL BIOS"
        case .lab: "TEST LAB"
        }
    }

    var title: String {
        switch self {
        case .build: "Plan your PC."
        case .firmware: "Tune your BIOS."
        case .lab: "Put it under load."
        }
    }

    var detail: String {
        switch self {
        case .build: "Enter your own parts and check sockets, memory, storage and power before you build."
        case .firmware: "Choose a boot device, tune memory speed and select a fan curve for this build."
        case .lab: "Simulate heat, power draw and memory errors. Open History to review or export a test."
        }
    }

    var symbol: String {
        switch self {
        case .build: "cpu"
        case .firmware: "slider.horizontal.3"
        case .lab: "waveform.path"
        }
    }

    var accent: Color {
        switch self {
        case .build: CopperInk.mint
        case .firmware: CopperInk.lavender
        case .lab: CopperInk.copper
        }
    }
}
