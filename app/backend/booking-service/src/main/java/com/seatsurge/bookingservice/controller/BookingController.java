package com.seatsurge.bookingservice.controller;

import com.seatsurge.bookingservice.dto.BookingResponse;
import com.seatsurge.bookingservice.dto.CreateBookingRequest;
import com.seatsurge.bookingservice.dto.PageResponse;
import com.seatsurge.bookingservice.service.BookingService;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/bookings")
public class BookingController {

  private final BookingService bookingService;

  public BookingController(BookingService bookingService) {
    this.bookingService = bookingService;
  }

  @PostMapping
  public ResponseEntity<BookingResponse> createBooking(@AuthenticationPrincipal Jwt jwt,
      @Valid @RequestBody CreateBookingRequest request) {
    BookingResponse booking = bookingService.createBooking(
        userId(jwt), request.eventId(), request.quantity());
    return ResponseEntity.status(HttpStatus.CREATED).body(booking);
  }

  @GetMapping
  public PageResponse<BookingResponse> getMyBookings(@AuthenticationPrincipal Jwt jwt,
      @RequestParam(defaultValue = "0") int page,
      @RequestParam(defaultValue = "20") int size) {
    return bookingService.getMyBookings(userId(jwt), page, size);
  }

  @DeleteMapping("/{id}")
  public ResponseEntity<Void> cancelBooking(@AuthenticationPrincipal Jwt jwt, @PathVariable Long id) {
    bookingService.cancelBooking(userId(jwt), id);
    return ResponseEntity.noContent().build();
  }

  private static Long userId(Jwt jwt) {
    return Long.valueOf(jwt.getSubject());
  }
}
