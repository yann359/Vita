import SwiftUI
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

enum Photo {
    static func decode(_ bytes: Data, side: Int = 1440) throws -> CGImage {
        let opts: [CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceThumbnailMaxPixelSize:side,kCGImageSourceCreateThumbnailWithTransform:true,
            kCGImageSourceShouldCacheImmediately:true]
        guard let src = CGImageSourceCreateWithData(bytes as CFData,nil),
              let image = CGImageSourceCreateThumbnailAtIndex(src,0,opts as CFDictionary)
        else { throw VitaError("无法读取照片，请选择其他图片。") }
        return image
    }
    static func normalize(_ data: Data, crop: CGRect? = nil) throws -> Data {
        var image = try decode(data)
        if let crop {
            let w = CGFloat(image.width), h = CGFloat(image.height)
            let rect = CGRect(x:crop.minX*w,y:crop.minY*h,width:crop.width*w,height:crop.height*h)
            guard let section = image.cropping(to:rect) else { throw VitaError("裁剪区域无效") }
            image = section
        }
        let output = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(output,UTType.jpeg.identifier as CFString,1,nil)
        else { throw VitaError("无法编码照片") }
        CGImageDestinationAddImage(dest,image,[kCGImageDestinationLossyCompressionQuality:0.83] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { throw VitaError("无法保存照片") }
        return output as Data
    }
}
final class Camera: NSObject, ObservableObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    @Published var issue: String?
    @Published var data: Data?
    @Published var taking = false
    @Published var hasFlash = false
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label:"vita.camera")
    private let output = AVCapturePhotoOutput()
    private var device: AVCaptureDevice?
    @MainActor func start() async {
        issue = nil
        guard await AVCaptureDevice.requestAccess(for:.video) else {
            issue = "相机未获授权。可前往设置允许访问，或从相册导入。"
            return
        }
        guard !Task.isCancelled else { return }
        queue.async {
            if self.device == nil {
                guard let dev = AVCaptureDevice.default(.builtInWideAngleCamera,for:.video,position:.back),
                      let input = try? AVCaptureDeviceInput(device:dev), self.session.canAddInput(input)
                else { self.fail("无法使用后置相机，可从相册导入。"); return }
                self.session.beginConfiguration()
                self.session.sessionPreset = .photo
                self.session.addInput(input)
                guard self.session.canAddOutput(self.output) else {
                    self.session.removeInput(input)
                    self.session.commitConfiguration()
                    self.fail("相机输出不可用"); return
                }
                self.session.addOutput(self.output)
                self.session.commitConfiguration()
                self.device = dev
                DispatchQueue.main.async { self.hasFlash = dev.hasFlash }
            }
            if !self.session.isRunning { self.session.startRunning() }
        }
    }
    func stop() { queue.async { if self.session.isRunning { self.session.stopRunning() } } }
    func focus(_ point: CGPoint) {
        queue.async {
            guard let d = self.device, d.isFocusPointOfInterestSupported,
                  d.isFocusModeSupported(.autoFocus), (try? d.lockForConfiguration()) != nil else { return }
            defer { d.unlockForConfiguration() }
            d.focusPointOfInterest = point
            d.focusMode = .autoFocus
        }
    }
    func fail(_ text: String) { DispatchQueue.main.async { self.issue = text; self.taking = false } }
    func snap(flash: Bool) {
        taking = true
        queue.async {
            guard self.session.isRunning else { self.fail("相机未就绪，请重试。"); return }
            let settings = AVCapturePhotoSettings()
            if flash && self.output.supportedFlashModes.contains(.on) { settings.flashMode = .on }
            self.output.capturePhoto(with:settings,delegate:self)
        }
    }
    func photoOutput(_ output: AVCapturePhotoOutput,didFinishProcessingPhoto photo:AVCapturePhoto,error:Error?) {
        guard error == nil, let raw = photo.fileDataRepresentation() else { fail("拍摄失败，请重试"); return }
        DispatchQueue.main.async { self.data = raw; self.taking = false }
    }
}
final class Finder: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    var camera: Camera?
    @objc func tap(_ action: UITapGestureRecognizer) {
        let pt = action.location(in:self)
        camera?.focus(preview.captureDevicePointConverted(fromLayerPoint:pt))
        let mark = UIView(frame:CGRect(x:0,y:0,width:68,height:68))
        mark.center = pt
        mark.layer.cornerRadius = 18
        mark.layer.borderColor = UIColor.systemYellow.cgColor
        mark.layer.borderWidth = 1.5
        addSubview(mark)
        UIView.animate(withDuration:0.65,animations:{ mark.alpha = 0 },completion:{ _ in mark.removeFromSuperview() })
    }
}
struct Viewfinder: UIViewRepresentable {
    let camera: Camera
    func makeUIView(context: Context) -> Finder {
        let view = Finder()
        view.camera = camera
        view.preview.session = camera.session
        view.preview.videoGravity = .resizeAspectFill
        view.addGestureRecognizer(UITapGestureRecognizer(target:view,action:#selector(Finder.tap(_:))))
        return view
    }
    func updateUIView(_ uiView: Finder,context:Context) {}
}
