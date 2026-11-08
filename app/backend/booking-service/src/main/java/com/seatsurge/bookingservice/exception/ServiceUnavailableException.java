package com.seatsurge.bookingservice.exception;

public class ServiceUnavailableException extends RuntimeException {

  public ServiceUnavailableException(String service, Throwable cause) {
    super(service + " is unavailable, please try again later", cause);
  }
}
