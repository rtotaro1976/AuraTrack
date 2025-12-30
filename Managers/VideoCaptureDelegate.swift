import AVFoundation

final class VideoCaptureDelegate: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let poseManager: PoseDetectionManager
    
    init(poseManager: PoseDetectionManager) {
        self.poseManager = poseManager
        super.init()
    }
    
    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        Task { @MainActor in
            poseManager.processFrame(sampleBuffer)
        }
    }
}
