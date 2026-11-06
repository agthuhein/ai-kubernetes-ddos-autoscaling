// Our own error types. Services throw them; the error handler (middleware)
// turns them into JSON: {"error": code, "message": ...} with the right status.

export class AppError extends Error {
  constructor(status, code, message) {
    super(message);
    this.status = status; // HTTP status code
    this.code = code; // short machine-readable code
  }
}

export class BadRequestError extends AppError {
  constructor(message) {
    super(400, 'bad_request', message);
  }
}

export class UnauthorizedError extends AppError {
  constructor(message = 'authentication required') {
    super(401, 'unauthorized', message);
  }
}

export class NotFoundError extends AppError {
  constructor(message) {
    super(404, 'not_found', message);
  }
}

export class ConflictError extends AppError {
  constructor(message) {
    super(409, 'conflict', message);
  }
}
