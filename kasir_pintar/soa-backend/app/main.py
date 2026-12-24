from contextlib import asynccontextmanager

from fastapi import FastAPI

from .broker import broker
from .middleware import JWTAuthMiddleware
from .routes import router


@asynccontextmanager
async def lifespan(app: FastAPI):
    await broker.start_consumer("nexapos.events")
    yield
    await broker.stop_consumer()


app = FastAPI(
    title="NexaPos SOA & Web Services API",
    version="2.0.0",
    description="Layanan SOA NexaPos dengan HTTP 1.0/2.0, JWT Middleware, Event-Driven Pub/Sub, dan Locust Load Testing.",
    lifespan=lifespan,
)

app.add_middleware(JWTAuthMiddleware)
app.include_router(router)


@app.get("/")
async def root():
    return {
        "service": "NexaPos SOA & Web Services",
        "docs": "/docs",
        "health": "/api/health",
    }
