import AVFoundation
import PhotosUI
import SwiftUI
import UIKit

/// The camera in Today's field: take a photo or choose one, and pick words from it.
struct PhotoWordsButton: View {
    let language: LearningLanguage

    @State private var source: PhotoSource?
    @State private var choosing = false
    @State private var chosen: PhotosPickerItem?
    @State private var cameraDenied = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        Menu {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button("Take photo", systemImage: "camera", action: takePhoto)
            }
            Button("Choose photo", systemImage: "photo.on.rectangle") { choosing = true }
        } label: {
            Image(systemName: "camera.fill")
                .font(.body.weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .frame(width: 30, height: 30)
        }
        .primaryAction()
        .buttonBorderShape(.circle)
        .accessibilityLabel(Text("Words from a photo"))
        .photosPicker(isPresented: $choosing, selection: $chosen, matching: .images)
        .onChange(of: chosen) { _, item in
            guard let item else { return }
            chosen = nil
            source = .library(item)
        }
        .fullScreenCover(item: $source) { PhotoWordsFlow(source: $0, language: language) }
        .alert("Echoknot can't use the camera", isPresented: $cameraDenied) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Allow Camera in Settings to take a photo.")
        }
    }

    private func takePhoto() {
        Task {
            if await AVCaptureDevice.requestAccess(for: .video) { source = .camera } else { cameraDenied = true }
        }
    }
}

/// The system camera, for one photo. Hands back nil when it's cancelled.
struct CameraPicker: UIViewControllerRepresentable {
    let done: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (UIImage?) -> Void

        init(done: @escaping (UIImage?) -> Void) { self.done = done }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            done(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}
