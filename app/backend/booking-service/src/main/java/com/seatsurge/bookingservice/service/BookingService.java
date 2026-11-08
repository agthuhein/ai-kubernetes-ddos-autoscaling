package com.seatsurge.bookingservice.service;

import com.seatsurge.bookingservice.client.EventServiceClient;
import com.seatsurge.bookingservice.client.ReserveResult;
import com.seatsurge.bookingservice.dto.BookingResponse;
import com.seatsurge.bookingservice.dto.PageResponse;
import com.seatsurge.bookingservice.entity.Booking;
import com.seatsurge.bookingservice.exception.BadRequestException;
import com.seatsurge.bookingservice.exception.ResourceNotFoundException;
import com.seatsurge.bookingservice.mapper.BookingMapper;
import com.seatsurge.bookingservice.repository.BookingRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;

@Service
public class BookingService {

  private static final Logger log = LoggerFactory.getLogger(BookingService.class);
  private static final int MAX_PAGE_SIZE = 50;

  private final BookingRepository bookingRepository;
  private final EventServiceClient eventServiceClient;
  private final BookingMapper bookingMapper;

  public BookingService(BookingRepository bookingRepository,
      EventServiceClient eventServiceClient,
      BookingMapper bookingMapper) {
    this.bookingRepository = bookingRepository;
    this.eventServiceClient = eventServiceClient;
    this.bookingMapper = bookingMapper;
  }

  public BookingResponse createBooking(Long userId, Long eventId, int quantity) {
    ReserveResult reserved = eventServiceClient.reserveSeats(eventId, quantity);

    try {
      Booking booking = Booking.confirmed(userId, eventId, quantity, reserved.priceCents());
      return bookingMapper.toResponse(bookingRepository.save(booking));
    } catch (RuntimeException saveFailed) {
      log.error("Saving booking failed after seats were reserved (event {}, qty {}) - releasing seats",
          eventId, quantity, saveFailed);
      releaseSeatsQuietly(eventId, quantity);
      throw saveFailed;
    }
  }

  public PageResponse<BookingResponse> getMyBookings(Long userId, int page, int size) {
    return PageResponse.from(
        bookingRepository.findByUserIdOrderByCreatedAtDesc(userId, toPageable(page, size)),
        bookingMapper::toResponse);
  }

  public void cancelBooking(Long userId, Long bookingId) {
    Booking booking = bookingRepository.findByIdAndUserId(bookingId, userId)
        .orElseThrow(() -> new ResourceNotFoundException("booking", bookingId));

    if (booking.isCancelled()) {
      return;
    }

    eventServiceClient.releaseSeats(booking.getEventId(), booking.getQuantity());
    booking.cancel();
    bookingRepository.save(booking);
  }

  private void releaseSeatsQuietly(Long eventId, int quantity) {
    try {
      eventServiceClient.releaseSeats(eventId, quantity);
    } catch (RuntimeException e) {
      log.error("Could not release seats for event {} (qty {}) - needs manual check", eventId, quantity, e);
    }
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
