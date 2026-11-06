package com.seatsurge.eventservice.controller;

import com.seatsurge.eventservice.dto.VenueResponse;
import com.seatsurge.eventservice.service.VenueService;
import java.util.List;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/venues")
public class VenueController {

  private final VenueService venueService;

  public VenueController(VenueService venueService) {
    this.venueService = venueService;
  }

  /** GET /api/venues - all venues */
  @GetMapping
  public List<VenueResponse> getAllVenues() {
    return venueService.getAllVenues();
  }
}
