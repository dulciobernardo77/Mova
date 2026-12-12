package com.mova.nutrition.api.dto;

import java.time.LocalDate;

/** Water total for a day, returned after each increment so the client needs no second call. */
public record WaterView(LocalDate date, int waterMl) {
}
