package com.seatsurge.bookingservice.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.LocalDateTime;
import java.time.ZoneOffset;

@Entity
@Table(name = "booking")
public class Booking {

  @Id
  @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(name = "user_id", nullable = false)
  private Long userId;

  @Column(name = "event_id", nullable = false)
  private Long eventId;

  @Column(nullable = false)
  private int quantity;

  @Column(name = "unit_price_cents", nullable = false)
  private int unitPriceCents;

  @Column(name = "total_cents", nullable = false)
  private int totalCents;

  @Enumerated(EnumType.STRING)
  @Column(nullable = false, length = 20)
  private BookingStatus status;

  @Column(name = "created_at", nullable = false)
  private LocalDateTime createdAt;

  @Column(name = "cancelled_at")
  private LocalDateTime cancelledAt;

  protected Booking() {
  }

  public static Booking confirmed(Long userId, Long eventId, int quantity, int unitPriceCents) {
    Booking booking = new Booking();
    booking.userId = userId;
    booking.eventId = eventId;
    booking.quantity = quantity;
    booking.unitPriceCents = unitPriceCents;
    booking.totalCents = quantity * unitPriceCents;
    booking.status = BookingStatus.CONFIRMED;
    booking.createdAt = LocalDateTime.now(ZoneOffset.UTC);
    return booking;
  }

  public void cancel() {
    this.status = BookingStatus.CANCELLED;
    this.cancelledAt = LocalDateTime.now(ZoneOffset.UTC);
  }

  public boolean isCancelled() {
    return status == BookingStatus.CANCELLED;
  }

  public Long getId() {
    return id;
  }

  public Long getUserId() {
    return userId;
  }

  public Long getEventId() {
    return eventId;
  }

  public int getQuantity() {
    return quantity;
  }

  public int getUnitPriceCents() {
    return unitPriceCents;
  }

  public int getTotalCents() {
    return totalCents;
  }

  public BookingStatus getStatus() {
    return status;
  }

  public LocalDateTime getCreatedAt() {
    return createdAt;
  }

  public LocalDateTime getCancelledAt() {
    return cancelledAt;
  }
}
