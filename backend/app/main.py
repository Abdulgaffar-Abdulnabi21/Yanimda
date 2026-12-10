from fastapi import FastAPI
from app.api.routes.account import router as account_router
from app.api.routes.care import router as care_router
from app.api.routes.care_dashboard import router as care_dashboard_router
from app.api.routes.care_safety import router as care_safety_router
from app.api.routes.wellness import router as wellness_router
from sqlalchemy import text
from app.api import water
from app.api.routes.users import router as users_router
from app.db.session import engine
from app.api.routes.auth import router as auth_router
from app.api import tasks
from app.api.routes.profile import router as profile_router
from app.api.routes.medications import router as medications_router
from app.api.routes.medication_schedules import (
    router as medication_schedules_router,
)
from app.api.routes.medication_logs import (
    router as medication_logs_router,
)
from app.api.routes.today import router as today_router
from app.api.routes.appointments import (
    router as appointments_router,
)
app = FastAPI(
    title="Yanımda API",
    version="0.1.0",
    description="Yanımda mobil uygulamasının backend servisi",
)
app.include_router(users_router)
app.include_router(account_router)
app.include_router(auth_router)
app.include_router(water.router)
app.include_router(profile_router)
app.include_router(medications_router)
app.include_router(medication_schedules_router)
app.include_router(medication_logs_router)
app.include_router(today_router)
app.include_router(tasks.router)
app.include_router(appointments_router)
app.include_router(wellness_router)
app.include_router(care_router)
app.include_router(care_dashboard_router)
app.include_router(care_safety_router)
@app.get("/")
def root():
    return {
        "message": "Yanımda API çalışıyor."
    }


@app.get("/health")
def health():
    return {
        "status": "ok",
        "service": "yanimda-backend"
    }


@app.get("/db-health", include_in_schema=False)
def database_health():
    from fastapi.responses import JSONResponse
    from sqlalchemy.exc import SQLAlchemyError

    try:
        with engine.connect() as connection:
            connection.execute(text("SELECT 1"))
    except SQLAlchemyError:
        return JSONResponse(
            status_code=503,
            content={"status": "unavailable"},
        )

    return {"status": "ok"}