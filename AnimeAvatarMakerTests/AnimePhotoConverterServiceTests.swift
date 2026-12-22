import Foundation
import Testing
import UIKit
@testable import AnimeAvatarMaker

struct AnimePhotoConverterServiceTests {

    private func makeSamplePhoto(size: CGSize = CGSize(width: 240, height: 240)) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor(red: 0.95, green: 0.85, blue: 0.88, alpha: 1.0).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIColor(red: 0.96, green: 0.82, blue: 0.74, alpha: 1.0).setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 60, y: 50, width: 120, height: 140))
            UIColor(red: 0.28, green: 0.18, blue: 0.16, alpha: 1.0).setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 88, y: 96, width: 20, height: 20))
            ctx.cgContext.fillEllipse(in: CGRect(x: 132, y: 96, width: 20, height: 20))
        }
    }

    @Test("全4スタイルのオンデバイスアニメ変換が正常に画像を返すこと")
    func convertAllStyles() async {
        let converter = AnimePhotoConverterService()
        let sample = makeSamplePhoto()

        for style in AnimePhotoStyle.allCases {
            let output = await converter.convert(image: sample, style: style, intensity: 0.85)
            #expect(output != nil)
            if let output {
                #expect(Int(output.size.width) == 240)
                #expect(Int(output.size.height) == 240)
            }
        }
    }
}
