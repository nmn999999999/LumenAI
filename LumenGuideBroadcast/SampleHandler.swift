import ActivityKit
import ReplayKit
import CoreImage

final class SampleHandler: RPBroadcastSampleHandler {
    private var session: GuideSession?
    private var lastFrame = -Double.infinity
    private var lastPublished = -Double.infinity
    private var stopped = false

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        guard let pending = GuideSession.read(), pending.step == .waiting,
              Date().timeIntervalSince(pending.updated) < 120, pending.attributes.expires > Date() else {
            stop("请先在 LumenAI 打开「手机指导」，选择要做的事。")
            return
        }
        session = pending
        publish(.step(0))
    }

    override func broadcastPaused() { publish(.paused) }
    override func broadcastResumed() { publish(.unknown) }

    override func broadcastFinished() {
        guard let session else { return }
        if GuideSession.read()?.attributes.sessionID == session.attributes.sessionID { GuideSession.clear() }
        let identifier = session.attributes.sessionID
        Task {
            for activity in Activity<GuideActivity>.activities where activity.attributes.sessionID == identifier {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        guard !stopped, sampleBufferType == .video, let session else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastFrame >= 2 else { return }
        lastFrame = now
        guard Date() < session.attributes.expires, GuideSession.read()?.attributes.sessionID == session.attributes.sessionID else {
            stop("本次手机指导已结束。")
            return
        }
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        autoreleasepool {
            let orientation = (CMGetAttachment(sampleBuffer, key: RPVideoSampleOrientationKey as CFString, attachmentModeOut: nil) as? NSNumber)?.int32Value ?? 1
            let image = CIImage(cvPixelBuffer: buffer).oriented(forExifOrientation: orientation)
            let step = GuideReader.read(image, for: session.attributes.goal)
            if step == .privatePage {
                stop("此页可能含有敏感信息，已停止共享。")
            } else {
                publish(step)
            }
        }
    }

    private func publish(_ step: GuideStep) {
        guard !stopped, var next = session else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard next.step != step || now - lastPublished >= 12 else { return }
        guard GuideSession.read()?.attributes.sessionID == next.attributes.sessionID else { return }
        next.step = step
        next.updated = Date()
        do { try next.write() } catch {
            stop("无法更新指导，请重新开启共享。")
            return
        }
        session = next
        lastPublished = now
        let attributes = next.attributes
        Task {
            for activity in Activity<GuideActivity>.activities where activity.attributes.sessionID == attributes.sessionID {
                await activity.update(GuideActivity.content(step, until: attributes.expires))
            }
        }
    }

    private func stop(_ reason: String) {
        stopped = true
        broadcastFinished()
        finishBroadcastWithError(NSError(domain: "LumenGuide", code: 1, userInfo: [NSLocalizedDescriptionKey: reason]))
    }
}
