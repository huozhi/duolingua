#if HY_MT
import Foundation
#if os(iOS)
import llama
#endif

// Waiting requests suspend instead of tying up Swift worker threads on a lock.
actor TranslationEngine {
    static let shared = TranslationEngine()
    private var started = false

    func warmUp() {
        guard !started, !Task.isCancelled else { return }
        started = true
        // Exercise both prompt evaluation and single-token Metal kernels.
        _ = HyMT.shared.generate("Hello", from: .en, to: .zh, limit: 2)
    }

    func translate(_ text: String, from source: Language, to target: Language) -> String? {
        guard !Task.isCancelled else { return nil }
        started = true
        return HyMT.shared.generate(text, from: source, to: target)
    }
}

// A single context keeps the model warm and serializes the three target languages.
final class HyMT: @unchecked Sendable {
    private let lock = NSLock()
    private var stopped = false

    private func shutdown() {
        lock.lock()
        defer { lock.unlock() }
        stopped = true
        if let context { llama_free(context) }
        if let model { llama_model_free(model) }
        llama_backend_free()
    }

    static let shared = HyMT()
    static let file = Bundle.main.url(forResource: "hy-mt", withExtension: "gguf")
    private var model: OpaquePointer?
    private var context: OpaquePointer?

    private func load() -> Bool {
        if context != nil { return true }
        guard let path = Self.file?.path else { return false }
        llama_backend_init()
        guard let weights = llama_model_load_from_file(path, llama_model_default_params()) else { return false }
        var params = llama_context_default_params()
        params.n_ctx = 2048
        params.n_batch = 2048
        guard let ctx = llama_init_from_model(weights, params) else {
            llama_model_free(weights)
            return false
        }
        atexit { HyMT.shared.shutdown() }
        model = weights
        context = ctx
        return true
    }

    private func prompt(_ text: String, from source: Language, to target: Language) -> String {
        let instruction: String
        if source == .zh || target == .zh {
            let name = switch target {
            case .zh: "中文"
            case .de: "德语"
            case .es: "西班牙语"
            case .en: "英语"
            }
            instruction = "将以下文本翻译为\(name)，注意只需要输出翻译后的结果，不要额外解释："
        } else {
            let name = target == .de ? "German" : target == .es ? "Spanish" : "English"
            instruction = "Translate the following segment into \(name), without additional explanation."
        }
        // Single user turn from HY-MT 1.5's GGUF chat template.
        return "<｜hy_begin▁of▁sentence｜><｜hy_User｜>\(instruction)\n\n\(text)<｜hy_Assistant｜>"
    }

    func generate(_ text: String, from source: Language, to target: Language, limit: Int = 1536) -> String? {
        lock.lock()
        defer { lock.unlock() }
        guard !stopped, !Task.isCancelled, !text.contains("<｜hy_"), load(), let model, let context,
              let vocab = llama_model_get_vocab(model) else { return nil }
        let input = prompt(text, from: source, to: target)
        var tokens = [llama_token](repeating: 0, count: 2048)
        let count = llama_tokenize(vocab, input, Int32(input.utf8.count), &tokens, 2048, false, true)
        guard count > 0, count < 2048, !Task.isCancelled else { return nil }
        llama_memory_clear(llama_get_memory(context), false)
        guard let sampler = llama_sampler_init_greedy() else { return nil }
        defer { llama_sampler_free(sampler) }
        var output = [UInt8]()
        var piece = [CChar](repeating: 0, count: 512)
        var size = count
        for _ in 0..<min(limit, 2048 - Int(count)) {
            guard !Task.isCancelled else { return nil }
            let status = tokens.withUnsafeMutableBufferPointer {
                llama_decode(context, llama_batch_get_one($0.baseAddress, size))
            }
            guard status == 0 else { return nil }
            let token = llama_sampler_sample(sampler, context, -1)
            if llama_vocab_is_eog(vocab, token) {
                return String(bytes: output, encoding: .utf8)
            }
            let length = llama_token_to_piece(vocab, token, &piece, 512, 0, false)
            guard length > 0 else { return nil }
            output.append(contentsOf: piece.prefix(Int(length)).map { UInt8(bitPattern: $0) })
            tokens[0] = token
            size = 1
        }
        return nil
    }
}
#endif
