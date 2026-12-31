import Foundation
import SwiftUI
import UIKit
// quello di iOS che i gusci nominano e che qui non serve
class AVAudioInputNode {}
class SFSpeechRecognizer {}
class SFSpeechRecognitionTask {}
class SFSpeechAudioBufferRecognitionRequest {}
class SFSpeechRecognitionRequest {}
class CLHeading {}
class CLLocation: @unchecked Sendable {}
class CLLocationManager {}
protocol CLLocationManagerDelegate: AnyObject {}
// GestoFasce.swift: i gusci non tirano le estensioni dei tipi di Apple
extension UIPanGestureRecognizer {
    func spostamento(da partenza: CGPoint, in v: UIView?) -> CGPoint { .zero }
    func direzione(da partenza: CGPoint, in v: UIView?) -> CGPoint { .zero }
}
struct CLLocationCoordinate2D: Sendable { var latitude = 0.0, longitude = 0.0 }
