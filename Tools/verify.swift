import Foundation
import CryptoKit
let args = CommandLine.arguments
let key = try Curve25519.Signing.PublicKey(rawRepresentation:Data(base64Encoded:args[1])!)
let file = try Data(contentsOf:URL(fileURLWithPath:args[2]),options:.mappedIfSafe)
guard let signature = Data(base64Encoded:args[3]),key.isValidSignature(signature,for:file) else{exit(1)}
print("Ed25519 OK")
