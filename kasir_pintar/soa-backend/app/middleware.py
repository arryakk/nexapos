import os
import time
from typing import Callable

from fastapi import Request
from fastapi.responses import JSONResponse
import jwt
from starlette.middleware.base import BaseHTTPMiddleware

JWT_SECRET = os.getenv("SOA_JWT_SECRET", "nexapos-soa-secret-key-2026-trpl24-undiksha")
JWT_ALGORITHM = "HS256"

PUBLIC_PATHS = {
    "/",
    "/api/health",
    "/api/auth/login",
    "/docs",
    "/openapi.json",
    "/redoc",
}


def create_access_token(
    username: str,
    role: str,
    expires_in_sec: int = 3600,
    extra_claims: dict | None = None,
) -> str:
    now = int(time.time())
    payload = {
        "sub": username,
        "role": role,
        "iat": now,
        "exp": now + expires_in_sec,
    }
    if extra_claims:
        payload.update(extra_claims)
    return jwt.encode(payload, JWT_SECRET, algorithm=JWT_ALGORITHM)


class JWTAuthMiddleware(BaseHTTPMiddleware):
    """Middleware autentikasi JWT & otorisasi berbasis role."""

    async def dispatch(self, request: Request, call_next: Callable):
        path = request.url.path
        if path in PUBLIC_PATHS or request.method == "OPTIONS":
            return await call_next(request)

        auth_header = request.headers.get("Authorization", "")
        if not auth_header.startswith("Bearer "):
            return JSONResponse(
                status_code=401,
                content={
                    "error": "Unauthorized",
                    "detail": "Token Bearer tidak ditemukan pada header Authorization.",
                },
            )

        token = auth_header.removeprefix("Bearer ").strip()
        try:
            claims = jwt.decode(token, JWT_SECRET, algorithms=[JWT_ALGORITHM])
        except jwt.ExpiredSignatureError:
            return JSONResponse(
                status_code=401,
                content={"error": "Unauthorized", "detail": "Token sudah kedaluwarsa."},
            )
        except jwt.InvalidTokenError:
            return JSONResponse(
                status_code=401,
                content={"error": "Unauthorized", "detail": "Token JWT tidak valid."},
            )

        request.state.user = claims

        # Pembatasan endpoint sensitif (DELETE produk hanya untuk owner/admin)
        if request.method == "DELETE" and path.startswith("/api/products/"):
            role = claims.get("role", "")
            if role not in {"owner", "admin"}:
                return JSONResponse(
                    status_code=403,
                    content={
                        "error": "Forbidden",
                        "detail": f"Role '{role}' tidak diizinkan menghapus produk.",
                    },
                )

        return await call_next(request)
