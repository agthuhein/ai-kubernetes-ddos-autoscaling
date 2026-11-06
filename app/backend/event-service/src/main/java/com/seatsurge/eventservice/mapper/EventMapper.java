package com.seatsurge.eventservice.mapper;

import com.seatsurge.eventservice.dto.EventDetailResponse;
import com.seatsurge.eventservice.dto.EventResponse;
import com.seatsurge.eventservice.dto.VenueResponse;
import com.seatsurge.eventservice.entity.Event;
import com.seatsurge.eventservice.entity.Venue;
import org.springframework.stereotype.Component;

@Component
public class EventMapper {

  public VenueResponse toVenueResponse(Venue venue) {
    return new VenueResponse(
        venue.getId(),
        venue.getName(),
        venue.getCity(),
        venue.getCapacity());
  }

  public EventResponse toEventResponse(Event event) {
    return new EventResponse(
        event.getId(),
        event.getTitle(),
        event.getArtist(),
        event.getCategory(),
        event.getStartsAt(),
        event.getPriceCents(),
        event.getAvailableSeats(),
        toVenueResponse(event.getVenue()));
  }

  public EventDetailResponse toEventDetailResponse(Event event) {
    return new EventDetailResponse(
        event.getId(),
        event.getTitle(),
        event.getArtist(),
        event.getCategory(),
        event.getStartsAt(),
        event.getPriceCents(),
        event.getTotalSeats(),
        event.getAvailableSeats(),
        event.getDescription(),
        toVenueResponse(event.getVenue()));
  }
}
