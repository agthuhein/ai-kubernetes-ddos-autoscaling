package com.seatsurge.eventservice.config;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.env.Environment;
import org.springframework.stereotype.Component;

@Component
public class WarmUpRunner implements ApplicationRunner {

  private static final Logger log = LoggerFactory.getLogger(WarmUpRunner.class);
  private static final String[] WORDS = { "rock", "jazz", "night", "live", "tour", "festival" };

  private final Environment environment;
  private final int requests;
  private final Duration maxTime;

  public WarmUpRunner(Environment environment,
      @Value("${seatsurge.warmup.requests:2000}") int requests,
      @Value("${seatsurge.warmup.max-seconds:60}") int maxSeconds) {
    this.environment = environment;
    this.requests = requests;
    this.maxTime = Duration.ofSeconds(maxSeconds);
  }

  @Override
  public void run(ApplicationArguments args) {
    if (requests <= 0) {
      log.info("Warm-up disabled");
      return;
    }
    String port = environment.getProperty("local.server.port",
        environment.getProperty("server.port", "8080"));
    String baseUrl = "http://127.0.0.1:" + port;
    HttpClient client = HttpClient.newBuilder()
        .connectTimeout(Duration.ofSeconds(2))
        .build();

    log.info("Warm-up started: up to {} requests to {}", requests, baseUrl);
    long start = System.nanoTime();
    long deadline = start + maxTime.toNanos();
    int sent = 0;
    int ok = 0;
    while (sent < requests && System.nanoTime() < deadline) {
      if (send(client, baseUrl + pathFor(sent))) {
        ok++;
      }
      sent++;
    }
    long millis = Duration.ofNanos(System.nanoTime() - start).toMillis();
    log.info("Warm-up finished: {} requests ({} OK) in {} ms - now ready for traffic", sent, ok, millis);
  }

  /** The same public endpoints real visitors use (read-only, no seat changes). */
  private static String pathFor(int i) {
    return switch (i % 4) {
      case 0 -> "/api/events?page=" + (i % 20) + "&size=20";
      case 1 -> "/api/events/" + (1 + i % 2000);
      case 2 -> "/api/events/search?q=" + WORDS[i % WORDS.length] + "&size=20";
      default -> "/api/venues";
    };
  }

  private static boolean send(HttpClient client, String url) {
    HttpRequest request = HttpRequest.newBuilder(URI.create(url))
        .timeout(Duration.ofSeconds(5))
        .GET()
        .build();
    try {
      return client.send(request, HttpResponse.BodyHandlers.discarding()).statusCode() == 200;
    } catch (IOException e) {
      return false;
    } catch (InterruptedException e) {
      Thread.currentThread().interrupt();
      return false;
    }
  }
}
