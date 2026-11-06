package com.seatsurge.eventservice.service;

import com.seatsurge.eventservice.dto.ReserveResponse;
import com.seatsurge.eventservice.entity.Event;
import com.seatsurge.eventservice.exception.ResourceNotFoundException;
import com.seatsurge.eventservice.exception.SoldOutException;
import com.seatsurge.eventservice.repository.EventRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SeatService {

  private final EventRepository eventRepository;

  public SeatService(EventRepository eventRepository) {
    this.eventRepository = eventRepository;
  }

  @Transactional
  public ReserveResponse reserveSeats(Long eventId, int quantity) {
    Event event = eventRepository.findById(eventId)
        .orElseThrow(() -> new ResourceNotFoundException("event", eventId));

    int updatedRows = eventRepository.reserveSeats(eventId, quantity);
    if (updatedRows == 0) {
      throw new SoldOutException(eventId, quantity);
    }
    return new ReserveResponse(eventId, quantity, event.getPriceCents());
  }

  @Transactional
  public void releaseSeats(Long eventId, int quantity) {
    int updatedRows = eventRepository.releaseSeats(eventId, quantity);
    if (updatedRows == 0) {
      throw new ResourceNotFoundException("event", eventId);
    }
  }
}
