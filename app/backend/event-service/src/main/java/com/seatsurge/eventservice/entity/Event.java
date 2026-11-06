package com.seatsurge.eventservice.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import java.time.LocalDateTime;

@Entity
@Table(name = "event")
public class Event {
  @Id
  private Long id;

  @ManyToOne(fetch = FetchType.EAGER, optional = false)
  @JoinColumn(name = "venue_id", nullable = false)
  private Venue venue;

  @Column(nullable = false, length = 160)
  private String title;

  @Column(nullable = false, length = 120)
  private String artist;

  @Column(nullable = false, length = 20)
  private String category;

  @Column(name = "starts_at", nullable = false)
  private LocalDateTime startsAt;

  @Column(name = "price_cents", nullable = false)
  private int priceCents;

  @Column(name = "total_seats", nullable = false)
  private int totalSeats;

  @Column(name = "available_seats", nullable = false)
  private int availableSeats;

  @Column(columnDefinition = "TEXT")
  private String description;

  protected Event() {
  }

  public Long getId() {
    return id;
  }

  public void setId(Long id) {
    this.id = id;
  }

  public Venue getVenue() {
    return venue;
  }

  public void setVenue(Venue venue) {
    this.venue = venue;
  }

  public String getTitle() {
    return title;
  }

  public void setTitle(String title) {
    this.title = title;
  }

  public String getArtist() {
    return artist;
  }

  public void setArtist(String artist) {
    this.artist = artist;
  }

  public String getCategory() {
    return category;
  }

  public void setCategory(String category) {
    this.category = category;
  }

  public LocalDateTime getStartsAt() {
    return startsAt;
  }

  public void setStartsAt(LocalDateTime startsAt) {
    this.startsAt = startsAt;
  }

  public int getPriceCents() {
    return priceCents;
  }

  public void setPriceCents(int priceCents) {
    this.priceCents = priceCents;
  }

  public int getTotalSeats() {
    return totalSeats;
  }

  public void setTotalSeats(int totalSeats) {
    this.totalSeats = totalSeats;
  }

  public int getAvailableSeats() {
    return availableSeats;
  }

  public void setAvailableSeats(int availableSeats) {
    this.availableSeats = availableSeats;
  }

  public String getDescription() {
    return description;
  }

  public void setDescription(String description) {
    this.description = description;
  }

  @Override
  public String toString() {
    return "Event [id=" + id + ", venue=" + venue + ", title=" + title + ", artist=" + artist + ", category=" + category
        + ", startsAt=" + startsAt + ", priceCents=" + priceCents + ", totalSeats=" + totalSeats + ", availableSeats="
        + availableSeats + ", description=" + description + ", getId()=" + getId() + ", getVenue()=" + getVenue()
        + ", getTitle()=" + getTitle() + ", getClass()=" + getClass() + ", getArtist()=" + getArtist()
        + ", getCategory()=" + getCategory() + ", getStartsAt()=" + getStartsAt() + ", getPriceCents()="
        + getPriceCents() + ", getTotalSeats()=" + getTotalSeats() + ", getAvailableSeats()=" + getAvailableSeats()
        + ", getDescription()=" + getDescription() + ", hashCode()=" + hashCode() + ", toString()=" + super.toString()
        + "]";
  }

  

}
