/// Paces the frames that the animations of a hosting view ask for when they change nothing on screen, such as an
/// animation scrolled out of sight. The clock still ticks 60 times a second, but after half a second of frames that
/// show nothing new only one tick in six makes a frame. The animations go by time, so they are where they should be
/// when they come back into sight. Anything that draws the window again brings back the full rate at once.
@MainActor final class _FramePacer {
    /// Frames in a row that changed nothing before it slows down: half a second at 60 frames a second.
    static let idleFrameLimit = 30
    /// While slowed down, one tick in this many makes a frame: 10 frames a second.
    static let slowTickInterval = 6

    private var idleFrames = 0
    private var skippedTicks = 0

    init() {}

    /// Whether it is slowed down now.
    var isSlowedDown: Bool { idleFrames >= Self.idleFrameLimit }

    /// Whether this tick of the clock should make a frame.
    func shouldMakeFrame() -> Bool {
        guard isSlowedDown else { return true }
        skippedTicks += 1
        guard skippedTicks >= Self.slowTickInterval else { return false }
        skippedTicks = 0
        return true
    }

    /// Tells it whether the frame it let through changed what is on screen.
    func frameMade(changedScreen: Bool) {
        if changedScreen { reset() } else { idleFrames = min(idleFrames + 1, Self.idleFrameLimit) }
    }

    /// The window was drawn again, for whatever reason: frames go at the full rate again.
    func reset() {
        idleFrames = 0
        skippedTicks = 0
    }
}
