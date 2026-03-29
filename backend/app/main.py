"""PaceShift — AI-powered adaptive learning companion."""

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.agents import auth, orchestrator, schedule, content, engagement, analytics

app = FastAPI(
    title="PaceShift API",
    description="Multi-agent backend for adaptive learning",
    version="0.1.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Mount agent routers
app.include_router(auth.router)
app.include_router(orchestrator.router)
app.include_router(schedule.router)
app.include_router(content.router)
app.include_router(engagement.router)
app.include_router(analytics.router)


@app.get("/")
async def root():
    return {"service": "PaceShift API", "version": "0.1.0", "status": "running"}


@app.get("/health")
async def health():
    return {"status": "ok"}
