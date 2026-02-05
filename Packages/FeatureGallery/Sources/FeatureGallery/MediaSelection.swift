import AVFoundation
import UIKit

public enum MediaSelection {
  case image(UIImage, Data?, Data?)
  case video(AVAsset, UIImage?)
}
