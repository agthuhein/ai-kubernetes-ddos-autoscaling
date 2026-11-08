package com.seatsurge.bookingservice.repository;

import com.seatsurge.bookingservice.entity.Booking;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

public interface BookingRepository extends JpaRepository<Booking, Long> {

  Page<Booking> findByUserIdOrderByCreatedAtDesc(Long userId, Pageable pageable);

  Optional<Booking> findByIdAndUserId(Long id, Long userId);
}
