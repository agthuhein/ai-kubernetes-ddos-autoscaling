package com.seatsurge.bookingservice.dto;

import java.time.LocalDateTime;

public record BookingResponse(
    Long id,
    Long eventId,
    int quantity,
    int unitPriceCents,
    int totalCents,
    String status,
    LocalDateTime createdAt,
    LocalDateTime cancelledAt) {
}
