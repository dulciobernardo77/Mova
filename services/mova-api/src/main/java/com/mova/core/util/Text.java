package com.mova.core.util;

import java.text.Normalizer;
import java.util.Locale;

/**
 * Text utilities for search. Portuguese (Angola) users type food names with and without
 * accents, so {@code "feijão"} and {@code "feijao"} must resolve to the same row.
 */
public final class Text {

    private Text() {
    }

    /**
     * Lowercases, strips diacritics and collapses whitespace.
     * {@code "  Feijão de Óleo  de Palma "} becomes {@code "feijao de oleo de palma"}.
     */
    public static String normalize(String value) {
        if (value == null) {
            return null;
        }
        String decomposed = Normalizer.normalize(value, Normalizer.Form.NFD);
        return decomposed.replaceAll("\\p{M}", "")
                .toLowerCase(Locale.ROOT)
                .replaceAll("\\s+", " ")
                .trim();
    }

    public static String trimToNull(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }
}
