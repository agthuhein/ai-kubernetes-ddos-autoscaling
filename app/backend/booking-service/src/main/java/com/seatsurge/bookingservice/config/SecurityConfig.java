package com.seatsurge.bookingservice.config;

import java.nio.charset.StandardCharsets;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.web.SecurityFilterChain;

@Configuration
public class SecurityConfig {

  @Bean
  public SecurityFilterChain securityFilterChain(HttpSecurity http, JsonAuthenticationEntryPoint entryPoint)
      throws Exception {
    http
        .csrf(csrf -> csrf.disable()) // no cookies/sessions -> CSRF does not apply
        .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
        .authorizeHttpRequests(auth -> auth
            .requestMatchers("/health/**", "/metrics").permitAll()
            .requestMatchers("/api/**").authenticated()
            .anyRequest().permitAll()) // everything else does not exist -> 404
        .oauth2ResourceServer(oauth2 -> oauth2
            .jwt(jwt -> {
            }) // check "Authorization: Bearer <token>"
            .authenticationEntryPoint(entryPoint)) // our JSON for 401
        .exceptionHandling(errors -> errors.authenticationEntryPoint(entryPoint));
    return http.build();
  }

  /**
   * Checks token signatures with the SAME secret user-service signs with
   * (HS256 = HMAC-SHA256). Also checks the expiry time automatically.
   */
  @Bean
  public JwtDecoder jwtDecoder(@Value("${seatsurge.jwt.secret}") String secret) {
    SecretKeySpec key = new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HmacSHA256");
    return NimbusJwtDecoder.withSecretKey(key)
        .macAlgorithm(MacAlgorithm.HS256)
        .build();
  }
}
