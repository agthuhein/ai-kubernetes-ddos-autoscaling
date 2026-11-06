package com.seatsurge.eventservice.controller;

import com.seatsurge.eventservice.dto.EventDetailResponse;
import com.seatsurge.eventservice.dto.EventResponse;
import com.seatsurge.eventservice.dto.PageResponse;
import com.seatsurge.eventservice.service.EventService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/events")
public class EventController {

  private final EventService eventService;

  public EventController(EventService eventService) {
    this.eventService = eventService;
  }

  /** GET /api/events?page=0&size=20&category=concert - home page list */
  @GetMapping
  public PageResponse<EventResponse> getUpcomingEvents(
      @RequestParam(defaultValue = "0") int page,
      @RequestParam(defaultValue = "20") int size,
      @RequestParam(required = false) String category) {
    return eventService.getUpcomingEvents(page, size, category);
  }

  @GetMapping("/search")
  public PageResponse<EventResponse> searchEvents(
      @RequestParam String q,
      @RequestParam(defaultValue = "0") int page,
      @RequestParam(defaultValue = "20") int size) {
    return eventService.searchEvents(q, page, size);
  }

  @GetMapping("/{id}")
  public EventDetailResponse getEvent(@PathVariable Long id) {
    return eventService.getEvent(id);
  }
}
