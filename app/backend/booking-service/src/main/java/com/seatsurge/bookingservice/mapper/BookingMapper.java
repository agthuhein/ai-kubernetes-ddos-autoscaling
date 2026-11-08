package com.seatsurge.bookingservice.mapper;

import com.seatsurge.bookingservice.dto.BookingResponse;
import com.seatsurge.bookingservice.entity.Booking;
import org.springframework.stereotype.Component;

@Component
public class BookingMapper {

  public BookingResponse toResponse(Booking booking) {
    return new BookingResponse(
        booking.getId(),
        booking.getEventId(),
        booking.getQuantity(),
        booking.getUnitPriceCents(),
        booking.getTotalCents(),
        booking.getStatus().name(),
        booking.getCreatedAt(),
        booking.getCancelledAt());
  }
}
