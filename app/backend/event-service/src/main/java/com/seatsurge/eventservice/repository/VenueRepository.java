package com.seatsurge.eventservice.repository;

import org.springframework.data.jpa.repository.JpaRepository;

import com.seatsurge.eventservice.entity.Venue;

public interface VenueRepository extends JpaRepository<Venue, Long> {

}
