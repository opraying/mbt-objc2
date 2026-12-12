// Hand-written Swift bridge: CryptoKit is Swift-only, so these @_cdecl
// functions give it a C ABI that cryptokit.mbt binds. scripts/prebuild.mbtx
// compiles every package's *.swift into a static library per platform.
//
// Conventions: buffers are (pointer, length); outputs go to caller-owned
// buffers; functions return the byte count written, or a negative value
// (-1 bad input, -2 crypto failure, -3 output buffer too small).
import CryptoKit
import Foundation

@inline(__always)
private func bytes(_ p: UnsafePointer<UInt8>?, _ n: Int) -> Data {
  guard let p, n > 0 else { return Data() }
  return Data(bytes: p, count: n)
}

@inline(__always)
private func put<D: Sequence>(_ d: D, _ out: UnsafeMutablePointer<UInt8>?, _ cap: Int) -> Int
where D.Element == UInt8 {
  let a = Array(d)
  guard a.count <= cap, let out else { return -3 }
  a.withUnsafeBufferPointer { out.update(from: $0.baseAddress!, count: a.count) }
  return a.count
}

// MARK: - Hashes

@_cdecl("objc2_ck_sha256")
public func objc2_ck_sha256(_ p: UnsafePointer<UInt8>?, _ n: Int, _ out: UnsafeMutablePointer<UInt8>?) -> Int {
  put(SHA256.hash(data: bytes(p, n)), out, 32)
}

@_cdecl("objc2_ck_sha384")
public func objc2_ck_sha384(_ p: UnsafePointer<UInt8>?, _ n: Int, _ out: UnsafeMutablePointer<UInt8>?) -> Int {
  put(SHA384.hash(data: bytes(p, n)), out, 48)
}

@_cdecl("objc2_ck_sha512")
public func objc2_ck_sha512(_ p: UnsafePointer<UInt8>?, _ n: Int, _ out: UnsafeMutablePointer<UInt8>?) -> Int {
  put(SHA512.hash(data: bytes(p, n)), out, 64)
}

@_cdecl("objc2_ck_hmac_sha256")
public func objc2_ck_hmac_sha256(
  _ k: UnsafePointer<UInt8>?, _ kn: Int, _ p: UnsafePointer<UInt8>?, _ n: Int,
  _ out: UnsafeMutablePointer<UInt8>?
) -> Int {
  let mac = HMAC<SHA256>.authenticationCode(for: bytes(p, n), using: SymmetricKey(data: bytes(k, kn)))
  return put(mac, out, 32)
}

@_cdecl("objc2_ck_hkdf_sha256")
public func objc2_ck_hkdf_sha256(
  _ ikm: UnsafePointer<UInt8>?, _ ikmn: Int, _ salt: UnsafePointer<UInt8>?, _ saltn: Int,
  _ info: UnsafePointer<UInt8>?, _ infon: Int, _ out: UnsafeMutablePointer<UInt8>?, _ outn: Int
) -> Int {
  guard outn > 0, outn <= 255 * 32 else { return -1 }
  let key = HKDF<SHA256>.deriveKey(
    inputKeyMaterial: SymmetricKey(data: bytes(ikm, ikmn)), salt: bytes(salt, saltn),
    info: bytes(info, infon), outputByteCount: outn)
  return key.withUnsafeBytes { put($0, out, outn) }
}

// MARK: - AES-GCM / ChaChaPoly (combined = nonce || ciphertext || tag)

@_cdecl("objc2_ck_aes_gcm_seal")
public func objc2_ck_aes_gcm_seal(
  _ k: UnsafePointer<UInt8>?, _ kn: Int, _ p: UnsafePointer<UInt8>?, _ n: Int,
  _ aad: UnsafePointer<UInt8>?, _ aadn: Int, _ out: UnsafeMutablePointer<UInt8>?, _ cap: Int
) -> Int {
  guard [16, 24, 32].contains(kn) else { return -1 }
  guard let box = try? AES.GCM.seal(bytes(p, n), using: SymmetricKey(data: bytes(k, kn)), authenticating: bytes(aad, aadn)),
    let combined = box.combined
  else { return -2 }
  return put(combined, out, cap)
}

@_cdecl("objc2_ck_aes_gcm_open")
public func objc2_ck_aes_gcm_open(
  _ k: UnsafePointer<UInt8>?, _ kn: Int, _ c: UnsafePointer<UInt8>?, _ cn: Int,
  _ aad: UnsafePointer<UInt8>?, _ aadn: Int, _ out: UnsafeMutablePointer<UInt8>?, _ cap: Int
) -> Int {
  guard [16, 24, 32].contains(kn) else { return -1 }
  guard let box = try? AES.GCM.SealedBox(combined: bytes(c, cn)),
    let plain = try? AES.GCM.open(box, using: SymmetricKey(data: bytes(k, kn)), authenticating: bytes(aad, aadn))
  else { return -2 }
  return put(plain, out, cap)
}

@_cdecl("objc2_ck_chacha_seal")
public func objc2_ck_chacha_seal(
  _ k: UnsafePointer<UInt8>?, _ kn: Int, _ p: UnsafePointer<UInt8>?, _ n: Int,
  _ aad: UnsafePointer<UInt8>?, _ aadn: Int, _ out: UnsafeMutablePointer<UInt8>?, _ cap: Int
) -> Int {
  guard kn == 32 else { return -1 }
  guard let box = try? ChaChaPoly.seal(bytes(p, n), using: SymmetricKey(data: bytes(k, kn)), authenticating: bytes(aad, aadn))
  else { return -2 }
  return put(box.combined, out, cap)
}

@_cdecl("objc2_ck_chacha_open")
public func objc2_ck_chacha_open(
  _ k: UnsafePointer<UInt8>?, _ kn: Int, _ c: UnsafePointer<UInt8>?, _ cn: Int,
  _ aad: UnsafePointer<UInt8>?, _ aadn: Int, _ out: UnsafeMutablePointer<UInt8>?, _ cap: Int
) -> Int {
  guard kn == 32 else { return -1 }
  guard let box = try? ChaChaPoly.SealedBox(combined: bytes(c, cn)),
    let plain = try? ChaChaPoly.open(box, using: SymmetricKey(data: bytes(k, kn)), authenticating: bytes(aad, aadn))
  else { return -2 }
  return put(plain, out, cap)
}

// MARK: - Curve25519 (raw 32-byte keys)

@_cdecl("objc2_ck_x25519_generate")
public func objc2_ck_x25519_generate(_ priv: UnsafeMutablePointer<UInt8>?, _ pub: UnsafeMutablePointer<UInt8>?) -> Int {
  let k = Curve25519.KeyAgreement.PrivateKey()
  guard put(k.rawRepresentation, priv, 32) == 32 else { return -3 }
  return put(k.publicKey.rawRepresentation, pub, 32)
}

@_cdecl("objc2_ck_x25519_public")
public func objc2_ck_x25519_public(_ priv: UnsafePointer<UInt8>?, _ pub: UnsafeMutablePointer<UInt8>?) -> Int {
  guard let k = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: bytes(priv, 32)) else { return -1 }
  return put(k.publicKey.rawRepresentation, pub, 32)
}

@_cdecl("objc2_ck_x25519_shared")
public func objc2_ck_x25519_shared(
  _ priv: UnsafePointer<UInt8>?, _ peer: UnsafePointer<UInt8>?, _ out: UnsafeMutablePointer<UInt8>?
) -> Int {
  guard let k = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: bytes(priv, 32)),
    let p = try? Curve25519.KeyAgreement.PublicKey(rawRepresentation: bytes(peer, 32)),
    let s = try? k.sharedSecretFromKeyAgreement(with: p)
  else { return -2 }
  return s.withUnsafeBytes { put($0, out, 32) }
}

@_cdecl("objc2_ck_ed25519_generate")
public func objc2_ck_ed25519_generate(_ priv: UnsafeMutablePointer<UInt8>?, _ pub: UnsafeMutablePointer<UInt8>?) -> Int {
  let k = Curve25519.Signing.PrivateKey()
  guard put(k.rawRepresentation, priv, 32) == 32 else { return -3 }
  return put(k.publicKey.rawRepresentation, pub, 32)
}

@_cdecl("objc2_ck_ed25519_public")
public func objc2_ck_ed25519_public(_ priv: UnsafePointer<UInt8>?, _ pub: UnsafeMutablePointer<UInt8>?) -> Int {
  guard let k = try? Curve25519.Signing.PrivateKey(rawRepresentation: bytes(priv, 32)) else { return -1 }
  return put(k.publicKey.rawRepresentation, pub, 32)
}

@_cdecl("objc2_ck_ed25519_sign")
public func objc2_ck_ed25519_sign(
  _ priv: UnsafePointer<UInt8>?, _ m: UnsafePointer<UInt8>?, _ mn: Int, _ out: UnsafeMutablePointer<UInt8>?
) -> Int {
  guard let k = try? Curve25519.Signing.PrivateKey(rawRepresentation: bytes(priv, 32)),
    let sig = try? k.signature(for: bytes(m, mn))
  else { return -2 }
  return put(sig, out, 64)
}

@_cdecl("objc2_ck_ed25519_verify")
public func objc2_ck_ed25519_verify(
  _ pub: UnsafePointer<UInt8>?, _ m: UnsafePointer<UInt8>?, _ mn: Int, _ sig: UnsafePointer<UInt8>?, _ sn: Int
) -> Bool {
  guard let k = try? Curve25519.Signing.PublicKey(rawRepresentation: bytes(pub, 32)) else { return false }
  return k.isValidSignature(bytes(sig, sn), for: bytes(m, mn))
}
