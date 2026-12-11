package com.mova.core.util;

/**
 * Phone normalisation to E.164. Angola (+244) is the default market, and local numbers are
 * typically written as {@code 923 456 789} or {@code +244 923456789}.
 */
public final class PhoneNumbers {

    public static final String ANGOLA = "244";

    private PhoneNumbers() {
    }

    /**
     * @return the number in E.164 form ({@code +244923456789}) or {@code null} when the input
     *         cannot be interpreted as a plausible subscriber number.
     */
    public static String normalize(String raw, String defaultCountryCode) {
        if (raw == null) {
            return null;
        }
        String digits = raw.replaceAll("[^0-9+]", "");
        if (digits.isEmpty()) {
            return null;
        }

        String countryCode = defaultCountryCode == null ? ANGOLA : defaultCountryCode;

        if (digits.startsWith("00")) {
            digits = "+" + digits.substring(2);
        }
        if (digits.startsWith("+")) {
            return isPlausible(digits.substring(1)) ? digits : null;
        }
        if (digits.startsWith("0")) {
            String national = digits.replaceFirst("^0+", "");
            return isPlausible(countryCode + national) ? "+" + countryCode + national : null;
        }
        if (digits.startsWith(countryCode) && digits.length() > 9) {
            return isPlausible(digits) ? "+" + digits : null;
        }
        return isPlausible(countryCode + digits) ? "+" + countryCode + digits : null;
    }

    private static boolean isPlausible(String e164WithoutPlus) {
        return e164WithoutPlus.length() >= 9 && e164WithoutPlus.length() <= 15;
    }
}
