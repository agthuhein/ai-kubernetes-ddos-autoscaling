package com.seatsurge.eventservice.service;

import com.seatsurge.eventservice.dto.VenueResponse;
import com.seatsurge.eventservice.mapper.EventMapper;
import com.seatsurge.eventservice.repository.VenueRepository;
import java.util.List;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@Transactional(readOnly = true)
public class VenueService {

  private final VenueRepository venueRepository;
  private final EventMapper eventMapper;

  public VenueService(VenueRepository venueRepository, EventMapper eventMapper) {
    this.venueRepository = venueRepository;
    this.eventMapper = eventMapper;
  }

  public List<VenueResponse> getAllVenues() {
    return venueRepository.findAll(Sort.by("name")).stream()
        .map(eventMapper::toVenueResponse)
        .toList();
  }
}
