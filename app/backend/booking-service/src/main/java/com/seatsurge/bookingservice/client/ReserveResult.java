package com.seatsurge.bookingservice.client;

public record ReserveResult(Long eventId, int quantity, int priceCents) {
}
