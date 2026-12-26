import SwiftUI

/// A question mark that explains the part of the page it stands beside.
struct HelpButton<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            Image(systemName: "questionmark.circle").font(.system(size: 14)).foregroundStyle(Color.quiet)
                .frame(width: 22, height: 22).contentShape(Rectangle())
        }
        .buttonStyle(.plain).help("How it works").accessibilityLabel("How \(title) works")
        .popover(isPresented: $open, arrowEdge: .trailing) {
            VStack(alignment: .leading, spacing: 11, content: content)
                .font(.system(size: 13)).foregroundStyle(Color.ink)
                .padding(16).frame(width: 310, alignment: .leading)
        }
    }
}

struct CatHelp: View {
    var body: some View {
        HelpLine("moon.zzz", "It sleeps until you finish something, then wakes up and wanders along the bottom of your screen.")
        HelpLine("bell", "When a task is due, it comes and asks. Finish the task right there, or choose Later for 10 minutes. With Doing it comes back only when the task's time on the timetable ends.")
        HelpLine("heart", "It is happy about every task you finish, and most of all about a finished day.")
        HelpLine("pawprint", "Point at it, and press the button beside it to see what it does.")
        HelpLine("hand.raised", "Pick it up with the mouse to move it.")
        if Motion.exists { HelpLine("laptopcomputer", "Tilt the Mac to one side, and it slides down.") }
    }
}

struct PlantHelp: View {
    var body: some View {
        HelpLine("leaf", "Deploy one plant at a time. It stands on your screen and grows with the points you earn.")
        VStack(alignment: .leading, spacing: 8) {
            points(1, "A day with something finished")
            points(2, "A day with everything finished")
            Text("Today's points come in task by task.").font(.system(size: 12)).foregroundStyle(Color.quiet)
        }
        .padding(11).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.ink.opacity(0.05)))
        HelpLine("flag", "One point is one day of growth. The mushroom blooms after 1, the royal poinciana after \(Plant.krishnochura.days).")
        HelpLine("checkmark.shield", "A plant never shrinks, and keeps its points when you return it.")
        HelpLine("hand.raised", "Drag it by its pot to move it.")
    }

    private func points(_ n: Int, _ text: String) -> some View {
        HStack(spacing: 9) {
            Text("+\(n)").font(.system(size: 12, weight: .bold)).monospacedDigit().foregroundStyle(Color.page)
                .frame(width: 30, height: 20).background(Capsule().fill(TaskColor.green.shade))
            Text(text)
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("\(text): \(n) \(n == 1 ? "point" : "points")")
    }
}

private struct HelpLine: View {
    let symbol: String, text: String
    init(_ symbol: String, _ text: String) { (self.symbol, self.text) = (symbol, text) }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Image(systemName: symbol).font(.system(size: 12)).foregroundStyle(Color.brand).frame(width: 18).accessibilityHidden(true)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}
