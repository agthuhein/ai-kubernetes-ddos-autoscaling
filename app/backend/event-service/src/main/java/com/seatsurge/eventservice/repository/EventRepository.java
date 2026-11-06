package com.seatsurge.eventservice.repository;

import com.seatsurge.eventservice.entity.Event;
import java.time.LocalDateTime;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface EventRepository extends JpaRepository<Event, Long> {
  Page<Event> findByStartsAtAfterOrderByStartsAtAsc(LocalDateTime now, Pageable pageable);

  Page<Event> findByCategoryAndStartsAtAfterOrderByStartsAtAsc(
      String category, LocalDateTime now, Pageable pageable);

  @Query("""
      select e from Event e join e.venue v
      where e.title  like concat('%', :q, '%')
         or e.artist like concat('%', :q, '%')
         or v.name   like concat('%', :q, '%')
      order by e.startsAt asc
      """)
  Page<Event> search(@Param("q") String q, Pageable pageable);

  @Modifying
  @Query("""
      update Event e
      set e.availableSeats = e.availableSeats - :qty
      where e.id = :id and e.availableSeats >= :qty
      """)
  int reserveSeats(@Param("id") Long id, @Param("qty") int qty);

  @Modifying
  @Query("""
      update Event e
      set e.availableSeats = least(e.totalSeats, e.availableSeats + :qty)
      where e.id = :id
      """)
  int releaseSeats(@Param("id") Long id, @Param("qty") int qty);
}
