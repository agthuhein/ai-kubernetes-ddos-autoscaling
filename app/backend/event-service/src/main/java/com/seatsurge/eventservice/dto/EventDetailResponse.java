package com.seatsurge.eventservice.dto;

import java.time.LocalDateTime;

public record EventDetailResponse(
        Long id,
        String title,
        String artist,
        String category,
        LocalDateTime startsAt,
        int priceCents,
        int totalSeats,
        int availableSeats,
        String description,
        VenueResponse venue) {
}
