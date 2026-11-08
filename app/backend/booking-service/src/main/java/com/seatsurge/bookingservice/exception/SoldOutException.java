package com.seatsurge.bookingservice.exception;

public class SoldOutException extends RuntimeException {

  public SoldOutException(Long eventId, int requested) {
    super("not enough seats left for event " + eventId + " (requested " + requested + ")");
  }
}
