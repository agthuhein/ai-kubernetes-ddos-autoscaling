package com.seatsurge.eventservice.controller;

import com.seatsurge.eventservice.dto.ReserveResponse;
import com.seatsurge.eventservice.dto.SeatRequest;
import com.seatsurge.eventservice.service.SeatService;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/internal/events")
public class InternalSeatController {

  private final SeatService seatService;

  public InternalSeatController(SeatService seatService) {
    this.seatService = seatService;
  }

  @PostMapping("/{id}/reserve")
  public ReserveResponse reserveSeats(@PathVariable Long id,
      @Valid @RequestBody SeatRequest request) {
    return seatService.reserveSeats(id, request.quantity());
  }

  @PostMapping("/{id}/release")
  public ResponseEntity<Void> releaseSeats(@PathVariable Long id,
      @Valid @RequestBody SeatRequest request) {
    seatService.releaseSeats(id, request.quantity());
    return ResponseEntity.noContent().build();
  }
}
