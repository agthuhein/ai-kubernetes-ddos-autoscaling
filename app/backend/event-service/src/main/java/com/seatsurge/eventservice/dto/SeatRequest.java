package com.seatsurge.eventservice.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;

public record SeatRequest(
    @Min(value = 1, message = "quantity must be at least 1") @Max(value = 10, message = "quantity must be at most 10") int quantity) {
}
