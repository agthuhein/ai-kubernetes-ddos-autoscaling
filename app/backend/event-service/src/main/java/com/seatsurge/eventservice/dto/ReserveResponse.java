package com.seatsurge.eventservice.dto;

public record ReserveResponse(
    Long eventId,
    int quantity,
    int priceCents) {
}
