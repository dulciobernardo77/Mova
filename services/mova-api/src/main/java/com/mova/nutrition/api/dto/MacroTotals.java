package com.mova.nutrition.api.dto;

/** Sum of the macros of a set of meal items, rounded to one decimal to keep JSON small. */
public record MacroTotals(double kcal, double proteinG, double carbsG, double fatG) {

    public static final MacroTotals ZERO = new MacroTotals(0, 0, 0, 0);
}
