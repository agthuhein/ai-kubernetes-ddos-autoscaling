package com.seatsurge.eventservice.dto;

import java.time.LocalDateTime;

public record EventResponse(
    Long id,
    String title,
    String artist,
    String category,
    LocalDateTime startsAt,
    int priceCents,
    int availableSeats,
    VenueResponse venue) {
}
