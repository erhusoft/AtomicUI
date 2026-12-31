import Testing
@testable import AtomicUI

@MainActor
@Suite("FramePacer")
struct FramePacerTests {
    @Test
    func framesThatChangeTheScreenKeepTheFullRate() {
        let pacer = _FramePacer()
        for _ in 0..<100 {
            #expect(pacer.shouldMakeFrame())
            pacer.frameMade(changedScreen: true)
        }
        #expect(!pacer.isSlowedDown)
    }

    @Test
    func idleFramesSlowDownToOneTickInSix() {
        let pacer = _FramePacer()
        for _ in 0..<_FramePacer.idleFrameLimit {
            #expect(pacer.shouldMakeFrame())
            pacer.frameMade(changedScreen: false)
        }
        #expect(pacer.isSlowedDown)
        let made = (0..<60).filter { _ in
            let makes = pacer.shouldMakeFrame()
            if makes { pacer.frameMade(changedScreen: false) }
            return makes
        }.count
        #expect(made == 60 / _FramePacer.slowTickInterval)
    }

    @Test
    func aChangeOrARedrawBringsBackTheFullRate() {
        let pacer = _FramePacer()
        for _ in 0..<_FramePacer.idleFrameLimit { pacer.frameMade(changedScreen: false) }
        #expect(pacer.isSlowedDown)
        pacer.reset()
        #expect(!pacer.isSlowedDown)
        #expect(pacer.shouldMakeFrame())

        for _ in 0..<_FramePacer.idleFrameLimit { pacer.frameMade(changedScreen: false) }
        pacer.frameMade(changedScreen: true)
        #expect(!pacer.isSlowedDown)
    }
}
