import SwiftUI
import AVFoundation

struct BarcodeScannerView: UIViewControllerRepresentable {
    var supportedCodeTypes: [AVMetadataObject.ObjectType] = [.ean8, .ean13, .upce, .code128]
    var didFindCode: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> ScannerViewController {
        let vc = ScannerViewController()
        vc.supportedCodeTypes = supportedCodeTypes
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: ScannerViewController, context: Context) {}

    class Coordinator: NSObject, ScannerViewControllerDelegate {
        var parent: BarcodeScannerView

        init(parent: BarcodeScannerView) {
            self.parent = parent
        }

        func scannerViewController(_ controller: ScannerViewController, didCaptureCode code: String) {
            parent.didFindCode(code)
        }

        func scannerViewControllerDidFail(_ controller: ScannerViewController, error: Error) {
            // handle if needed
        }
    }
}

// UIKit controller that manages AVCaptureSession
protocol ScannerViewControllerDelegate: AnyObject {
    func scannerViewController(_ controller: ScannerViewController, didCaptureCode code: String)
    func scannerViewControllerDidFail(_ controller: ScannerViewController, error: Error)
}

class ScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var captureSession: AVCaptureSession?
    var previewLayer: AVCaptureVideoPreviewLayer?
    weak var delegate: ScannerViewControllerDelegate?
    var supportedCodeTypes: [AVMetadataObject.ObjectType] = [.ean8, .ean13, .upce, .code128]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black
        configureCaptureSession()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.layer.bounds
    }

    func configureCaptureSession() {
        let session = AVCaptureSession()

        guard let videoCaptureDevice = AVCaptureDevice.default(for: .video) else {
            delegate?.scannerViewControllerDidFail(self, error: NSError(domain: "Scanner", code: -1, userInfo: [NSLocalizedDescriptionKey: "Kamera bulunamadı"]))
            return
        }

        guard let videoInput = try? AVCaptureDeviceInput(device: videoCaptureDevice) else {
            delegate?.scannerViewControllerDidFail(self, error: NSError(domain: "Scanner", code: -2, userInfo: [NSLocalizedDescriptionKey: "Kamera girişine erişilemiyor"]))
            return
        }

        if session.canAddInput(videoInput) {
            session.addInput(videoInput)
        } else {
            delegate?.scannerViewControllerDidFail(self, error: NSError(domain: "Scanner", code: -3, userInfo: [NSLocalizedDescriptionKey: "Kamera input eklenemedi"]))
            return
        }

        let metadataOutput = AVCaptureMetadataOutput()
        if session.canAddOutput(metadataOutput) {
            session.addOutput(metadataOutput)

            metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
            metadataOutput.metadataObjectTypes = supportedCodeTypes
        } else {
            delegate?.scannerViewControllerDidFail(self, error: NSError(domain: "Scanner", code: -4, userInfo: [NSLocalizedDescriptionKey: "Metadata output eklenemedi"]))
            return
        }

        previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer?.videoGravity = .resizeAspectFill
        if let pl = previewLayer {
            view.layer.addSublayer(pl)
        }

        captureSession = session
        session.startRunning()
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        for metadata in metadataObjects {
            guard let readableObject = metadata as? AVMetadataMachineReadableCodeObject,
                  let stringValue = readableObject.stringValue else { continue }

            // Found a code — stop and report
            captureSession?.stopRunning()
            delegate?.scannerViewController(self, didCaptureCode: stringValue)
            return
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        captureSession?.stopRunning()
    }
}
