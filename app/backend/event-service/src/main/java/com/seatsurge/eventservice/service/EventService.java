package com.seatsurge.eventservice.service;

import com.seatsurge.eventservice.dto.EventDetailResponse;
import com.seatsurge.eventservice.dto.EventResponse;
import com.seatsurge.eventservice.dto.PageResponse;
import com.seatsurge.eventservice.entity.Event;
import com.seatsurge.eventservice.exception.BadRequestException;
import com.seatsurge.eventservice.exception.ResourceNotFoundException;
import com.seatsurge.eventservice.mapper.EventMapper;
import com.seatsurge.eventservice.repository.EventRepository;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@Transactional(readOnly = true)
public class EventService {

  private static final int MAX_PAGE_SIZE = 50;
  private static final int MAX_SEARCH_LENGTH = 100;

  private final EventRepository eventRepository;
  private final EventMapper eventMapper;

  public EventService(EventRepository eventRepository, EventMapper eventMapper) {
    this.eventRepository = eventRepository;
    this.eventMapper = eventMapper;
  }

  public PageResponse<EventResponse> getUpcomingEvents(int page, int size, String category) {
    Pageable pageable = toPageable(page, size);
    LocalDateTime now = LocalDateTime.now(ZoneOffset.UTC);

    Page<Event> events;
    if (category == null || category.isBlank()) {
      events = eventRepository.findByStartsAtAfterOrderByStartsAtAsc(now, pageable);
    } else {
      String normalizedCategory = category.trim().toUpperCase();
      events = eventRepository.findByCategoryAndStartsAtAfterOrderByStartsAtAsc(
          normalizedCategory, now, pageable);
    }
    return PageResponse.from(events, eventMapper::toEventResponse);
  }

  public PageResponse<EventResponse> searchEvents(String query, int page, int size) {
    String term = (query == null) ? "" : query.trim();
    if (term.isEmpty() || term.length() > MAX_SEARCH_LENGTH) {
      throw new BadRequestException("search term must be 1-" + MAX_SEARCH_LENGTH + " characters");
    }
    Page<Event> events = eventRepository.search(term, toPageable(page, size));
    return PageResponse.from(events, eventMapper::toEventResponse);
  }

  public EventDetailResponse getEvent(Long id) {
    Event event = eventRepository.findById(id)
        .orElseThrow(() -> new ResourceNotFoundException("event", id));
    return eventMapper.toEventDetailResponse(event);
  }

  private Pageable toPageable(int page, int size) {
    if (page < 0) {
      throw new BadRequestException("page must be 0 or greater");
    }
    if (size < 1 || size > MAX_PAGE_SIZE) {
      throw new BadRequestException("size must be between 1 and " + MAX_PAGE_SIZE);
    }
    return PageRequest.of(page, size);
  }
}
