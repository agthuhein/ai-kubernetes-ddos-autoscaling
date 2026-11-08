package com.seatsurge.bookingservice.config;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.time.Instant;
import org.springframework.http.MediaType;
import org.springframework.security.core.AuthenticationException;
import org.springframework.security.web.AuthenticationEntryPoint;
import org.springframework.stereotype.Component;

@Component
public class JsonAuthenticationEntryPoint implements AuthenticationEntryPoint {

  @Override
  public void commence(HttpServletRequest request, HttpServletResponse response,
      AuthenticationException authException) throws IOException {
    boolean hasToken = request.getHeader("Authorization") != null;
    String message = hasToken ? "invalid or expired token" : "missing Bearer token";

    response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
    response.setContentType(MediaType.APPLICATION_JSON_VALUE);
    response.getWriter().write("""
        {"error":"unauthorized","message":"%s","path":"%s","timestamp":"%s"}"""
        .formatted(message, safe(request.getRequestURI()), Instant.now()));
  }

  private static String safe(String text) {
    return text.replace("\\", "%5C").replace("\"", "%22");
  }
}
