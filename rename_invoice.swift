import Foundation
import Vision
import PDFKit
import CoreGraphics
import ImageIO

// Suppress the annoying system-level CoreGraphics malformed PDF warnings globally
freopen("/dev/null", "a", stderr)

// MARK: - Shell Argument Parser (Fixes spaces in paths)
func parseShellArguments(_ string: String) -> [String] {
    var args: [String] = []
    var currentArg = ""
    var inSingleQuote = false
    var inDoubleQuote = false
    var escapeNext = false
    
    for char in string {
        if escapeNext {
            currentArg.append(char)
            escapeNext = false
            continue
        }
        
        if char == "\\" {
            escapeNext = true
            continue
        }
        
        if inSingleQuote {
            if char == "'" { inSingleQuote = false } else { currentArg.append(char) }
            continue
        }
        
        if inDoubleQuote {
            if char == "\"" { inDoubleQuote = false } else { currentArg.append(char) }
            continue
        }
        
        if char == "'" { inSingleQuote = true; continue }
        if char == "\"" { inDoubleQuote = true; continue }
        
        if char.isWhitespace {
            if !currentArg.isEmpty {
                args.append(currentArg)
                currentArg = ""
            }
            continue
        }
        
        currentArg.append(char)
    }
    
    if !currentArg.isEmpty { args.append(currentArg) }
    return args
}

// MARK: - Regex Extraction Helper
func findInvoiceNumber(in text: String) -> String? {
    let labelPattern = "(?:发票号码|发票号|票号|No)"
    guard let labelRegex = try? NSRegularExpression(pattern: labelPattern, options: .caseInsensitive),
          let labelMatch = labelRegex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else {
        return nil
    }

    let labelRange = labelMatch.range
    let labelEndIndex = text.index(text.startIndex, offsetBy: labelRange.upperBound)
    
    let searchWindow = 200
    let searchEndIndex = text.index(labelEndIndex, offsetBy: searchWindow)
    let searchWindowText = String(text[labelEndIndex..<searchEndIndex])
    
    let numPattern = "(\\d{8,20})"
    if let numRegex = try? NSRegularExpression(pattern: numPattern),
       let numMatch = numRegex.firstMatch(in: searchWindowText, range: NSRange(searchWindowText.startIndex..., in: searchWindowText)) {
        let numRange = numMatch.range(at: 1)
        if numRange.location != NSNotFound {
            return String(searchWindowText[Range(numRange, in: searchWindowText)!])
        }
    }
    
    let lines = text.components(separatedBy: .newlines)
    if let labelLineIndex = lines.firstIndex(where: { $0.range(of: labelPattern, options: .caseInsensitive) != nil }) {
        for i in 1...3 {
            if labelLineIndex + i < lines.count {
                let nextLine = lines[labelLineIndex + i]
                if let numMatch = nextLine.range(of: numPattern, options: .regularExpression) {
                    return String(nextLine[numMatch])
                }
            }
        }
    }
    
    return nil
}

// MARK: - Vision OCR Engine
func performOCR(on cgImage: CGImage) -> String? {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.recognitionLanguages = ["zh-Hans", "en"]

    do {
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        try handler.perform([request])
        guard let observations = request.results else { return nil }
        return observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    } catch {
        return nil
    }
}

// MARK: - Core Processing Function
func processFile(at fileURL: URL) -> Bool {
    let ext = fileURL.pathExtension.lowercased()
    var invoiceNo: String?
    
    if ext == "pdf" {
        if let pdf = PDFDocument(url: fileURL),
           let page = pdf.page(at: 0),
           let text = page.string, !text.isEmpty {
            invoiceNo = findInvoiceNumber(in: text)
        }
        
        if invoiceNo == nil {
            guard let pdf = PDFDocument(url: fileURL),
                  let page = pdf.page(at: 0) else { return false }

            let scale: CGFloat = 2.0
            let rect = page.bounds(for: .mediaBox)
            let width = Int(rect.width * scale)
            let height = Int(rect.height * scale)

            guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }

            context.scaleBy(x: scale, y: scale)
            context.concatenate(CGAffineTransform(scaleX: 1, y: -1).translatedBy(x: 0, y: -rect.height))
            page.draw(with: .mediaBox, to: context)

            if let cgImage = context.makeImage(), let text = performOCR(on: cgImage) {
                invoiceNo = findInvoiceNumber(in: text)
            }
        }
        
    } else if ["jpg", "jpeg", "png"].contains(ext) {
        guard let imageSource = CGImageSourceCreateWithURL(fileURL as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(imageSource, 0, nil),
              let text = performOCR(on: cgImage) else {
            return false
        }
        invoiceNo = findInvoiceNumber(in: text)
    }
    
    if let no = invoiceNo {
        let newName = "\(no)-电子发票.\(ext)"
        let dir = fileURL.deletingLastPathComponent()
        let newURL = dir.appendingPathComponent(newName)
        
        if !FileManager.default.fileExists(atPath: newURL.path) {
            try? FileManager.default.moveItem(at: fileURL, to: newURL)
        }
        return true
    }
    return false
}

// MARK: - CLI Argument Parsing
let args = CommandLine.arguments
if args.count < 2 {
    print("Usage: rename-invoice <file_or_folder_path> [more_paths...]")
    print("Example: rename-invoice ~/Downloads/invoice.pdf")
    exit(1)
}

let paths = Array(args.dropFirst())

// Use the custom parser instead of simple space splitting
let paths = parseShellArguments(rawInput)
var allFilesToProcess: [URL] = []

for path in paths {
    let inputURL = URL(fileURLWithPath: path) // URL automatically handles standard paths
    var isDirectory: ObjCBool = false

    guard FileManager.default.fileExists(atPath: inputURL.path, isDirectory: &isDirectory) else {
        print("\nError: The path does not exist: \(path)")
        continue
    }

    let supportedExtensions = ["pdf", "jpg", "jpeg", "png"]
    var filesToProcess: [URL] = []

    if isDirectory.boolValue {
        if let contents = try? FileManager.default.contentsOfDirectory(at: inputURL, includingPropertiesForKeys: nil) {
            filesToProcess = contents.filter { supportedExtensions.contains($0.pathExtension.lowercased()) }
        }
    } else {
        if supportedExtensions.contains(inputURL.pathExtension.lowercased()) {
            filesToProcess = [inputURL]
        } else {
            print("\nError: Unsupported file format for \(path). Please use PDF, JPG, or PNG.")
            continue
        }
    }

    allFilesToProcess.append(contentsOf: filesToProcess)
}

if allFilesToProcess.isEmpty {
    print("\nNo supported files (PDF/JPG/PNG) found.")
    exit(0)
}

// MARK: - Processing with Spinner Animation

var successCount = 0
var failCount = 0
var isDone = false

let processingQueue = DispatchQueue(label: "com.invoice.process", attributes: .concurrent)
processingQueue.async {
    for file in allFilesToProcess {
        if processFile(at: file) {
            successCount += 1
        } else {
            failCount += 1
        }
    }
    isDone = true
}

let spinnerChars = ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"]
var idx = 0

while !isDone {
    let char = spinnerChars[idx % spinnerChars.count]
    print("\rProceeding... \(char) ", terminator: "")
    fflush(stdout)
    idx += 1
    Thread.sleep(forTimeInterval: 0.08)
}

print("\u{001B}[2K\rDone! Success: \u{001B}[32m\(successCount)\u{001B}[0m | Failed: \u{001B}[31m\(failCount)\u{001B}[0m")
