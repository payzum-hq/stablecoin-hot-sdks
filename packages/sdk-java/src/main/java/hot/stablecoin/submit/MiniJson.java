package hot.stablecoin.submit;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

final class MiniJson {
    private final String input;
    private int pos;

    private MiniJson(String input) {
        this.input = input;
    }

    static Object parse(String input) {
        if (input == null || input.isBlank()) return null;
        MiniJson parser = new MiniJson(input);
        Object value = parser.readValue();
        parser.skipWhitespace();
        if (parser.pos != input.length()) throw new IllegalArgumentException("trailing JSON data");
        return value;
    }

    @SuppressWarnings("unchecked")
    static Map<String, Object> parseObject(String input) {
        Object value;
        try {
            value = parse(input);
        } catch (RuntimeException ex) {
            return Map.of();
        }
        return value instanceof Map<?, ?> ? (Map<String, Object>) value : Map.of();
    }

    static void writeString(StringBuilder sb, String value) {
        sb.append('"');
        for (int i = 0; i < value.length(); i++) {
            char c = value.charAt(i);
            switch (c) {
                case '"' -> sb.append("\\\"");
                case '\\' -> sb.append("\\\\");
                case '\n' -> sb.append("\\n");
                case '\r' -> sb.append("\\r");
                case '\t' -> sb.append("\\t");
                default -> {
                    if (c < 0x20) sb.append(String.format("\\u%04x", (int) c));
                    else sb.append(c);
                }
            }
        }
        sb.append('"');
    }

    private Object readValue() {
        skipWhitespace();
        if (pos >= input.length()) throw new IllegalArgumentException("unexpected end of JSON");
        char c = input.charAt(pos);
        return switch (c) {
            case '{' -> readObject();
            case '[' -> readArray();
            case '"' -> readString();
            case 't' -> readLiteral("true", Boolean.TRUE);
            case 'f' -> readLiteral("false", Boolean.FALSE);
            case 'n' -> readLiteral("null", null);
            default -> readNumber();
        };
    }

    private Map<String, Object> readObject() {
        pos++;
        Map<String, Object> map = new LinkedHashMap<>();
        skipWhitespace();
        if (peek('}')) { pos++; return map; }
        while (true) {
            skipWhitespace();
            String key = readString();
            skipWhitespace();
            expect(':');
            Object value = readValue();
            map.put(key, value);
            skipWhitespace();
            if (peek(',')) { pos++; continue; }
            expect('}');
            return map;
        }
    }

    private List<Object> readArray() {
        pos++;
        List<Object> list = new ArrayList<>();
        skipWhitespace();
        if (peek(']')) { pos++; return list; }
        while (true) {
            list.add(readValue());
            skipWhitespace();
            if (peek(',')) { pos++; continue; }
            expect(']');
            return list;
        }
    }

    private String readString() {
        expect('"');
        StringBuilder sb = new StringBuilder();
        while (pos < input.length()) {
            char c = input.charAt(pos++);
            if (c == '"') return sb.toString();
            if (c != '\\') { sb.append(c); continue; }
            if (pos >= input.length()) throw new IllegalArgumentException("bad escape");
            char e = input.charAt(pos++);
            switch (e) {
                case '"', '\\', '/' -> sb.append(e);
                case 'b' -> sb.append('\b');
                case 'f' -> sb.append('\f');
                case 'n' -> sb.append('\n');
                case 'r' -> sb.append('\r');
                case 't' -> sb.append('\t');
                case 'u' -> {
                    if (pos + 4 > input.length()) throw new IllegalArgumentException("bad unicode escape");
                    sb.append((char) Integer.parseInt(input.substring(pos, pos + 4), 16));
                    pos += 4;
                }
                default -> throw new IllegalArgumentException("bad escape");
            }
        }
        throw new IllegalArgumentException("unterminated string");
    }

    private Object readNumber() {
        int start = pos;
        while (pos < input.length() && "-+0123456789.eE".indexOf(input.charAt(pos)) >= 0) pos++;
        if (start == pos) throw new IllegalArgumentException("unexpected token");
        return Double.parseDouble(input.substring(start, pos));
    }

    private Object readLiteral(String text, Object value) {
        if (!input.startsWith(text, pos)) throw new IllegalArgumentException("unexpected literal");
        pos += text.length();
        return value;
    }

    private void skipWhitespace() {
        while (pos < input.length() && Character.isWhitespace(input.charAt(pos))) pos++;
    }

    private boolean peek(char c) {
        return pos < input.length() && input.charAt(pos) == c;
    }

    private void expect(char c) {
        if (!peek(c)) throw new IllegalArgumentException("expected " + c);
        pos++;
    }
}
