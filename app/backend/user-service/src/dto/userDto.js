// What the API returns for a user. Never includes the password hash.
export function toUserResponse(row) {
  return {
    id: row.id,
    email: row.email,
    name: row.name,
    createdAt: row.created_at,
  };
}
