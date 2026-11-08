package com.seatsurge.bookingservice.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;

public record CreateBookingRequest(
    @NotNull(message = "eventId is required") @Positive(message = "eventId must be a positive number") Long eventId,

    @Min(value = 1, message = "quantity must be at least 1") @Max(value = 10, message = "quantity must be at most 10") int quantity) {
}
