@preconcurrency import AVFoundation
import AppKit

@MainActor
final class IntruderPhotoManager: NSObject, ObservableObject {
    static let shared = IntruderPhotoManager()

    @Published private(set) var photos: [URL] = []
    @Published private(set) var isCapturing = false

    private var activeCaptureDelegate: PhotoCaptureDelegate?

    var photosDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("XLock/IntruderPhotos", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private override init() {
        super.init()
        reloadPhotos()
    }

    func reloadPhotos() {
        let fm = FileManager.default
        let items = (try? fm.contentsOfDirectory(
            at: photosDirectory,
            includingPropertiesForKeys: [.creationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        photos = items
            .filter { $0.pathExtension.lowercased() == "jpg" || $0.pathExtension.lowercased() == "jpeg" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    func requestCameraPermission(completion: @escaping (Bool) -> Void) {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            completion(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        default:
            completion(false)
        }
    }

    func capturePhoto(completion: ((URL?) -> Void)? = nil) {
        guard !isCapturing else {
            completion?(nil)
            return
        }
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else {
            completion?(nil)
            return
        }
        guard let device = AVCaptureDevice.default(for: .video) else {
            completion?(nil)
            return
        }

        isCapturing = true
        let session = AVCaptureSession()
        session.sessionPreset = .photo

        guard let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            isCapturing = false
            completion?(nil)
            return
        }
        session.addInput(input)

        let output = AVCapturePhotoOutput()
        guard session.canAddOutput(output) else {
            isCapturing = false
            completion?(nil)
            return
        }
        session.addOutput(output)

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let filename = "intruder_\(formatter.string(from: Date())).jpg"
        let destURL = photosDirectory.appendingPathComponent(filename)

        let delegate = PhotoCaptureDelegate(session: session, destinationURL: destURL) { [weak self] savedURL in
            Task { @MainActor [weak self] in
                self?.activeCaptureDelegate = nil
                self?.isCapturing = false
                self?.reloadPhotos()
                completion?(savedURL)
            }
        }
        activeCaptureDelegate = delegate

        DispatchQueue.global(qos: .userInitiated).async {
            session.startRunning()
            // Brief warmup so auto-exposure settles before snapping
            Thread.sleep(forTimeInterval: 0.35)
            let settings = AVCapturePhotoSettings()
            output.capturePhoto(with: settings, delegate: delegate)
        }
    }

    func pruneExpiredPhotos(retentionDays: Int) {
        guard retentionDays > 0 else { return }
        let cutoff = Date().addingTimeInterval(-Double(retentionDays) * 86400)
        let fm = FileManager.default
        for url in photos {
            if let attrs = try? fm.attributesOfItem(atPath: url.path),
               let created = attrs[.creationDate] as? Date,
               created < cutoff {
                try? fm.removeItem(at: url)
            }
        }
        reloadPhotos()
    }

    func deletePhoto(at url: URL) {
        try? FileManager.default.removeItem(at: url)
        reloadPhotos()
    }

    func deleteAllPhotos() {
        let fm = FileManager.default
        for url in photos {
            try? fm.removeItem(at: url)
        }
        reloadPhotos()
    }

    func formattedTimestamp(for url: URL) -> String {
        if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
           let created = attrs[.creationDate] as? Date {
            let df = DateFormatter()
            df.dateStyle = .medium
            df.timeStyle = .short
            return df.string(from: created)
        }
        return url.lastPathComponent
    }

    func openInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([photosDirectory])
    }

    func exportPhotos(to directory: URL) -> Int {
        let fm = FileManager.default
        var count = 0
        for url in photos {
            let dest = directory.appendingPathComponent(url.lastPathComponent)
            try? fm.removeItem(at: dest)
            if (try? fm.copyItem(at: url, to: dest)) != nil {
                count += 1
            }
        }
        return count
    }
}

private final class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    private let session: AVCaptureSession
    private let destinationURL: URL
    private let completion: (URL?) -> Void

    init(session: AVCaptureSession, destinationURL: URL, completion: @escaping (URL?) -> Void) {
        self.session = session
        self.destinationURL = destinationURL
        self.completion = completion
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        session.stopRunning()
        guard error == nil, let data = photo.fileDataRepresentation() else {
            completion(nil)
            return
        }
        do {
            try data.write(to: destinationURL, options: .atomic)
            completion(destinationURL)
        } catch {
            completion(nil)
        }
    }
}
