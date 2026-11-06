package com.seatsurge.eventservice.exception;

import com.seatsurge.eventservice.dto.ErrorResponse;
import jakarta.servlet.http.HttpServletRequest;
import java.time.Instant;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.HttpRequestMethodNotSupportedException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import org.springframework.web.servlet.resource.NoResourceFoundException;

@RestControllerAdvice
public class GlobalExceptionHandler {

  private static final Logger log = LoggerFactory.getLogger(GlobalExceptionHandler.class);

  @ExceptionHandler(ResourceNotFoundException.class)
  public ResponseEntity<ErrorResponse> handleNotFound(ResourceNotFoundException ex,
      HttpServletRequest request) {
    return error(HttpStatus.NOT_FOUND, "not_found", ex.getMessage(), request);
  }

  @ExceptionHandler(BadRequestException.class)
  public ResponseEntity<ErrorResponse> handleBadRequest(BadRequestException ex,
      HttpServletRequest request) {
    return error(HttpStatus.BAD_REQUEST, "bad_request", ex.getMessage(), request);
  }

  @ExceptionHandler(SoldOutException.class)
  public ResponseEntity<ErrorResponse> handleSoldOut(SoldOutException ex,
      HttpServletRequest request) {
    return error(HttpStatus.CONFLICT, "sold_out", ex.getMessage(), request);
  }

  // invalid input

  @ExceptionHandler(MethodArgumentNotValidException.class)
  public ResponseEntity<ErrorResponse> handleValidation(MethodArgumentNotValidException ex,
      HttpServletRequest request) {
    String message = ex.getBindingResult().getFieldErrors().stream()
        .map(fieldError -> fieldError.getDefaultMessage())
        .findFirst()
        .orElse("invalid request");
    return error(HttpStatus.BAD_REQUEST, "bad_request", message, request);
  }

  @ExceptionHandler(MethodArgumentTypeMismatchException.class)
  public ResponseEntity<ErrorResponse> handleTypeMismatch(MethodArgumentTypeMismatchException ex,
      HttpServletRequest request) {
    return error(HttpStatus.BAD_REQUEST, "bad_request",
        "invalid value for '" + ex.getName() + "'", request);
  }

  @ExceptionHandler(MissingServletRequestParameterException.class)
  public ResponseEntity<ErrorResponse> handleMissingParam(MissingServletRequestParameterException ex,
      HttpServletRequest request) {
    return error(HttpStatus.BAD_REQUEST, "bad_request",
        "missing parameter '" + ex.getParameterName() + "'", request);
  }

  @ExceptionHandler(HttpMessageNotReadableException.class)
  public ResponseEntity<ErrorResponse> handleUnreadableBody(HttpMessageNotReadableException ex,
      HttpServletRequest request) {
    return error(HttpStatus.BAD_REQUEST, "bad_request", "request body is not valid JSON", request);
  }

  @ExceptionHandler(NoResourceFoundException.class)
  public ResponseEntity<ErrorResponse> handleUnknownPath(NoResourceFoundException ex,
      HttpServletRequest request) {
    return error(HttpStatus.NOT_FOUND, "not_found", "no such endpoint", request);
  }

  @ExceptionHandler(HttpRequestMethodNotSupportedException.class)
  public ResponseEntity<ErrorResponse> handleWrongMethod(HttpRequestMethodNotSupportedException ex,
      HttpServletRequest request) {
    return error(HttpStatus.METHOD_NOT_ALLOWED, "method_not_allowed",
        ex.getMethod() + " is not supported here", request);
  }

  @ExceptionHandler(Exception.class)
  public ResponseEntity<ErrorResponse> handleUnexpected(Exception ex, HttpServletRequest request) {
    log.error("Unexpected error on {} {}", request.getMethod(), request.getRequestURI(), ex);
    return error(HttpStatus.INTERNAL_SERVER_ERROR, "internal_error",
        "unexpected error", request);
  }

  private ResponseEntity<ErrorResponse> error(HttpStatus status, String code, String message,
      HttpServletRequest request) {
    ErrorResponse body = new ErrorResponse(code, message, request.getRequestURI(), Instant.now());
    return ResponseEntity.status(status).body(body);
  }
}
