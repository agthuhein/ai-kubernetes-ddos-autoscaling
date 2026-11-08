package com.seatsurge.bookingservice.client;

import com.seatsurge.bookingservice.exception.BadRequestException;
import com.seatsurge.bookingservice.exception.ResourceNotFoundException;
import com.seatsurge.bookingservice.exception.ServiceUnavailableException;
import com.seatsurge.bookingservice.exception.SoldOutException;
import java.net.http.HttpClient;
import java.time.Duration;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.ResourceAccessException;
import org.springframework.web.client.RestClient;

@Component
public class EventServiceClient {

  private static final Logger log = LoggerFactory.getLogger(EventServiceClient.class);
  private static final String SERVICE_NAME = "event-service";

  private final RestClient restClient;

  public EventServiceClient(@Value("${seatsurge.event-service.base-url}") String baseUrl,
      @Value("${seatsurge.event-service.timeout}") Duration timeout) {
    HttpClient httpClient = HttpClient.newBuilder()
        .connectTimeout(timeout) // max time to connect
        .build();
    JdkClientHttpRequestFactory requestFactory = new JdkClientHttpRequestFactory(httpClient);
    requestFactory.setReadTimeout(timeout); // max time to wait for the answer

    this.restClient = RestClient.builder()
        .baseUrl(baseUrl)
        .requestFactory(requestFactory)
        .build();
  }

  /** Reserve seats. Returns the price per seat. 404 / 409 / 503 as exceptions. */
  public ReserveResult reserveSeats(Long eventId, int quantity) {
    try {
      return restClient.post()
          .uri("/internal/events/{id}/reserve", eventId)
          .contentType(MediaType.APPLICATION_JSON)
          .body(new SeatRequest(quantity))
          .retrieve()
          .body(ReserveResult.class);
    } catch (HttpStatusCodeException e) {
      throw translate(e, eventId, quantity);
    } catch (ResourceAccessException e) { // timeout, connection refused, ...
      log.warn("event-service not reachable while reserving event {}: {}", eventId, e.getMessage());
      throw new ServiceUnavailableException(SERVICE_NAME, e);
    }
  }

  /** Give seats back after a cancellation. */
  public void releaseSeats(Long eventId, int quantity) {
    try {
      restClient.post()
          .uri("/internal/events/{id}/release", eventId)
          .contentType(MediaType.APPLICATION_JSON)
          .body(new SeatRequest(quantity))
          .retrieve()
          .toBodilessEntity();
    } catch (HttpStatusCodeException e) {
      throw translate(e, eventId, quantity);
    } catch (ResourceAccessException e) {
      log.warn("event-service not reachable while releasing event {}: {}", eventId, e.getMessage());
      throw new ServiceUnavailableException(SERVICE_NAME, e);
    }
  }

  /**
   * Turn event-service's HTTP error into OUR exception (same meaning for our
   * client).
   */
  private RuntimeException translate(HttpStatusCodeException e, Long eventId, int quantity) {
    HttpStatus status = HttpStatus.resolve(e.getStatusCode().value());
    if (status == HttpStatus.NOT_FOUND) {
      return new ResourceNotFoundException("event", eventId);
    }
    if (status == HttpStatus.CONFLICT) {
      return new SoldOutException(eventId, quantity);
    }
    if (status == HttpStatus.BAD_REQUEST) {
      return new BadRequestException("invalid seat request for event " + eventId);
    }
    // 5xx or anything unexpected: event-service has a problem, not the user
    log.warn("event-service answered {} for event {}", e.getStatusCode(), eventId);
    return new ServiceUnavailableException(SERVICE_NAME, e);
  }
}
