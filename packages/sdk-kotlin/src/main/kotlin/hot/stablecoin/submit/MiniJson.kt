package hot.stablecoin.submit

import java.util.Locale

/** Minimal JSON serializer/parser so the SDK has zero runtime dependencies. */
internal object MiniJson {
    fun stringify(value: Any?): String = buildString { appendValue(this, value) }

    /** Returns the parsed value, or null for blank, malformed or trailing-garbage input. */
    fun parse(raw: String): Any? {
        if (raw.isBlank()) return null
        return try {
            val parser = Parser(raw)
            val value = parser.readValue()
            if (parser.atEnd()) value else null
        } catch (_: IllegalArgumentException) {
            null
        }
    }

    private fun appendValue(sb: StringBuilder, value: Any?) {
        when (value) {
            null -> sb.append("null")
            is String -> appendString(sb, value)
            is Boolean -> sb.append(value)
            is Double -> if (value.isFinite()) sb.append(value) else sb.append("null")
            is Float -> if (value.isFinite()) sb.append(value) else sb.append("null")
            is Number -> sb.append(value)
            is Map<*, *> -> {
                sb.append('{')
                var first = true
                for ((k, v) in value) {
                    if (k == null) continue
                    if (!first) sb.append(',')
                    first = false
                    appendString(sb, k.toString())
                    sb.append(':')
                    appendValue(sb, v)
                }
                sb.append('}')
            }
            is Iterable<*> -> {
                sb.append('[')
                var first = true
                for (item in value) {
                    if (!first) sb.append(',')
                    first = false
                    appendValue(sb, item)
                }
                sb.append(']')
            }
            else -> appendString(sb, value.toString())
        }
    }

    private fun appendString(sb: StringBuilder, value: String) {
        sb.append('"')
        for (c in value) {
            when (c) {
                '"' -> sb.append("\\\"")
                '\\' -> sb.append("\\\\")
                '\n' -> sb.append("\\n")
                '\r' -> sb.append("\\r")
                '\t' -> sb.append("\\t")
                else -> if (c.code < 0x20) sb.append(String.format(Locale.ROOT, "\\u%04x", c.code)) else sb.append(c)
            }
        }
        sb.append('"')
    }

    private class Parser(private val input: String) {
        private var pos = 0

        fun readValue(): Any? {
            skipWs()
            if (pos >= input.length) throw IllegalArgumentException("unexpected end")
            return when (input[pos]) {
                '{' -> readObject()
                '[' -> readArray()
                '"' -> readString()
                't' -> readLiteral("true", true)
                'f' -> readLiteral("false", false)
                'n' -> readLiteral("null", null)
                else -> readNumber()
            }
        }

        private fun readObject(): Map<String, Any?> {
            pos++
            val map = LinkedHashMap<String, Any?>()
            skipWs()
            if (peek('}')) { pos++; return map }
            while (true) {
                skipWs()
                val key = readString()
                skipWs()
                expect(':')
                map[key] = readValue()
                skipWs()
                if (peek(',')) { pos++; continue }
                expect('}')
                return map
            }
        }

        private fun readArray(): List<Any?> {
            pos++
            val list = ArrayList<Any?>()
            skipWs()
            if (peek(']')) { pos++; return list }
            while (true) {
                list.add(readValue())
                skipWs()
                if (peek(',')) { pos++; continue }
                expect(']')
                return list
            }
        }

        private fun readString(): String {
            expect('"')
            val sb = StringBuilder()
            while (pos < input.length) {
                val c = input[pos++]
                if (c == '"') return sb.toString()
                if (c != '\\') { sb.append(c); continue }
                if (pos >= input.length) break
                val e = input[pos++]
                when (e) {
                    '"', '\\', '/' -> sb.append(e)
                    'b' -> sb.append('\b')
                    'f' -> sb.append('\u000C')
                    'n' -> sb.append('\n')
                    'r' -> sb.append('\r')
                    't' -> sb.append('\t')
                    'u' -> {
                        if (pos + 4 > input.length) throw IllegalArgumentException("truncated escape")
                        val code = input.substring(pos, pos + 4).toIntOrNull(16)
                            ?: throw IllegalArgumentException("bad unicode escape")
                        sb.append(code.toChar())
                        pos += 4
                    }
                    else -> throw IllegalArgumentException("bad escape")
                }
            }
            throw IllegalArgumentException("unterminated string")
        }

        private fun readNumber(): Number {
            val start = pos
            while (pos < input.length && input[pos] in "-+0123456789.eE") pos++
            val text = input.substring(start, pos)
            val isFloat = text.contains('.') || text.contains('e') || text.contains('E')
            return (if (isFloat) text.toDoubleOrNull() else text.toLongOrNull() ?: text.toDoubleOrNull())
                ?: throw IllegalArgumentException("bad number")
        }

        private fun readLiteral(text: String, value: Any?): Any? {
            if (!input.startsWith(text, pos)) throw IllegalArgumentException("unexpected literal")
            pos += text.length
            return value
        }

        fun atEnd(): Boolean {
            skipWs()
            return pos == input.length
        }

        private fun skipWs() {
            while (pos < input.length && input[pos].isWhitespace()) pos++
        }

        private fun peek(c: Char) = pos < input.length && input[pos] == c

        private fun expect(c: Char) {
            if (!peek(c)) throw IllegalArgumentException("expected $c")
            pos++
        }
    }
}
