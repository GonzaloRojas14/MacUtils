/// Conversión entre claves de 4 letras ("PSTR") y el entero de 32 bits que
/// usa el SMC (cada letra es un byte, la primera en el byte más alto).
enum FourCC {
    static func encode(_ string: String) -> UInt32 {
        string.utf8.prefix(4).reduce(0) { ($0 << 8) | UInt32($1) }
    }

    static func decode(_ value: UInt32) -> String {
        let bytes = [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: value >> $0) }
        return String(decoding: bytes, as: UTF8.self)
    }
}
