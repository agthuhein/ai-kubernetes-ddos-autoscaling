package com.seatsurge.eventservice.dto;

public record VenueResponse(
    Long id,
    String name,
    String city,
    int capacity) {
}
