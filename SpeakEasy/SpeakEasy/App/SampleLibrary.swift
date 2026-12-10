//
//  SampleLibrary.swift
//  SpeakEasy
//
//  Sample documents for UI tests and App Store screenshots. Debug builds only.
//

#if DEBUG
import SwiftData
import UIKit

enum SampleLibrary {
    private struct Sample {
        let file: String
        let title: String
        let pages: [String]
        let source: String?
        let progress: Double
        let daysAgo: Double
    }

    static func populate(_ context: ModelContext) {
        let storage = DocumentStorage.standard
        try? FileManager.default.createDirectory(at: storage.directory, withIntermediateDirectories: true)
        for sample in samples {
            let url = storage.fileURL(for: sample.file)
            write(sample, to: url)
            let document = LibraryDocument(
                title: sample.title,
                fileName: sample.file,
                pageCount: sample.pages.count,
                sourceAddress: sample.source,
                addedAt: .now.addingTimeInterval(-sample.daysAgo * 86_400)
            )
            document.progress = sample.progress
            if sample.progress > 0 {
                document.lastPageIndex = min(Int(sample.progress * Double(sample.pages.count)), sample.pages.count - 1)
                document.lastOpenedAt = .now.addingTimeInterval(-sample.daysAgo * 3_600)
            }
            context.insert(document)
        }
        try? context.save()
    }

    private static func write(_ sample: Sample, to url: URL) {
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [kCGPDFContextTitle as String: sample.title]
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)
        let body = NSMutableParagraphStyle()
        body.lineSpacing = 4
        body.paragraphSpacing = 10
        try? renderer.writePDF(to: url) { context in
            for (index, page) in sample.pages.enumerated() {
                context.beginPage()
                var y: CGFloat = 64
                if index == 0 {
                    let title = NSAttributedString(string: sample.title, attributes: [
                        .font: UIFont.systemFont(ofSize: 26, weight: .bold),
                    ])
                    title.draw(in: CGRect(x: 64, y: y, width: 484, height: 80))
                    y += 72
                }
                let text = NSAttributedString(string: page, attributes: [
                    .font: UIFont(name: "Georgia", size: 13) ?? UIFont.systemFont(ofSize: 13),
                    .paragraphStyle: body,
                ])
                text.draw(in: CGRect(x: 64, y: y, width: 484, height: 792 - y - 64))
            }
        }
    }

    private static let samples: [Sample] = [
        Sample(
            file: "sample-night-skies.pdf",
            title: "A Field Guide to Night Skies",
            pages: [
                """
                On a clear night far from city lights, the sky holds a few thousand stars that the eye can see without help. Most people never notice more than a handful of them. Learning the sky is less about memorising names and more about learning to look.

                Start with the brightest patterns. In the northern sky, the seven stars of the Big Dipper turn slowly around the pole through the night. Follow the two stars at the end of its bowl and they point almost straight at Polaris, the star that barely moves at all.

                Give your eyes twenty minutes in the dark. Your pupils widen within seconds, but the chemistry of night vision takes much longer to settle. A single glance at a bright phone screen resets the clock, which is why astronomers use dim red lights.
                """,
                """
                The Moon changes the sky more than anything else. In the days around full Moon, its light washes out all but the brightest stars, so the best nights for faint objects come in the week either side of the new Moon.

                Planets are easy to tell apart from stars once you know the trick. Stars twinkle because their light arrives as a single point that the air bends back and forth. Planets show a tiny disc, so their light holds steady even low in the sky.

                A pair of ordinary binoculars reveals far more than most people expect. The craters along the edge of the lit Moon stand out in sharp relief, and the band of the Milky Way breaks apart into countless separate stars.
                """,
                """
                Meteor showers happen when Earth passes through the dust left behind by a comet. Each grain is smaller than a grain of sand, yet it burns brightly as it strikes the upper air at tens of kilometres per second.

                You need no equipment at all to enjoy a shower. Lie back, let your eyes take in as much of the sky as possible, and be patient. Rates rise after midnight, when your side of Earth faces forward into the stream.
                """,
                """
                Keeping a simple notebook makes every night more rewarding. Write down the date, the time, the weather and what you saw. Over a season you will watch the constellations drift westward as Earth moves along its orbit.

                The sky rewards those who return to it. The same stars that guided travellers for thousands of years are still there, waiting above the glow of our streets.
                """,
            ],
            source: nil,
            progress: 0.34,
            daysAgo: 0.1
        ),
        Sample(
            file: "sample-distributed-systems.pdf",
            title: "Notes on Distributed Systems",
            pages: [
                "A distributed system is one in which the failure of a computer you did not even know existed can make your own computer unusable. Designing for failure is therefore the first principle, not an afterthought.",
                "Every message sent across a network may be delayed, duplicated, reordered or lost. Protocols that assume otherwise work well in testing and fail in production.",
                "Consensus algorithms let a group of machines agree on a single value even when some of them crash. They trade speed for safety, and understanding that trade is the heart of the subject.",
            ],
            source: "https://example.org/notes/distributed-systems.pdf",
            progress: 0,
            daysAgo: 2
        ),
        Sample(
            file: "sample-bread.pdf",
            title: "The Quiet Art of Bread",
            pages: [
                "Bread asks for four things: flour, water, salt and time. The first three are cheap. The fourth is where the flavour comes from.",
                "A long, cool rise lets enzymes in the flour break starch into sugars that the crust later caramelises. That deep colour is the taste of patience.",
            ],
            source: nil,
            progress: 1,
            daysAgo: 6
        ),
        Sample(
            file: "sample-ocean.pdf",
            title: "Ocean Currents and Climate",
            pages: [
                "The oceans carry heat from the tropics towards the poles, softening the climate of coasts thousands of kilometres away.",
                "Deep currents move slowly, taking centuries to complete a single circuit of the globe. Their pace sets the rhythm of long-term climate.",
                "Measuring them takes fleets of floating instruments that drift, dive and surface to report what they found.",
            ],
            source: "https://example.org/papers/ocean-currents.pdf",
            progress: 0.62,
            daysAgo: 4
        ),
    ]
}
#endif
