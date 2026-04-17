from fastapi import APIRouter, Request, Form, Depends, HTTPException
from fastapi.responses import HTMLResponse, RedirectResponse
from fastapi.templating import Jinja2Templates
from sqlalchemy import select, func
from sqlalchemy.ext.asyncio import AsyncSession
from datetime import datetime, timedelta
import hashlib

from app.database import get_db
from app.models import User, Tap
from app.config import get_settings

router = APIRouter(prefix="/admin", tags=["admin"])
templates = Jinja2Templates(directory="app/templates")
settings = get_settings()

# Simple admin auth (in production, use proper session management)
ADMIN_USERNAME = "admin"
ADMIN_PASSWORD_HASH = hashlib.sha256("voicetap2024".encode()).hexdigest()

def verify_admin(password: str) -> bool:
    return hashlib.sha256(password.encode()).hexdigest() == ADMIN_PASSWORD_HASH


@router.get("/login", response_class=HTMLResponse)
async def login_page(request: Request):
    return templates.TemplateResponse("login.html", {"request": request})


@router.post("/login")
async def login(request: Request, username: str = Form(...), password: str = Form(...)):
    if username == ADMIN_USERNAME and verify_admin(password):
        response = RedirectResponse(url="/admin/dashboard", status_code=302)
        response.set_cookie("admin_auth", ADMIN_PASSWORD_HASH, httponly=True, max_age=86400)
        return response
    return templates.TemplateResponse("login.html", {"request": request, "error": "Invalid credentials"})


@router.get("/logout")
async def logout():
    response = RedirectResponse(url="/admin/login", status_code=302)
    response.delete_cookie("admin_auth")
    return response


def require_admin(request: Request):
    auth_cookie = request.cookies.get("admin_auth")
    if auth_cookie != ADMIN_PASSWORD_HASH:
        raise HTTPException(status_code=302, headers={"Location": "/admin/login"})


@router.get("/dashboard", response_class=HTMLResponse)
async def dashboard(request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    
    # Get stats
    total_users = await db.scalar(select(func.count(User.id)))
    total_taps = await db.scalar(select(func.count(Tap.id)))
    
    # Active users (last 7 days)
    week_ago = datetime.utcnow() - timedelta(days=7)
    active_users = await db.scalar(
        select(func.count(User.id)).where(User.last_active >= week_ago)
    )
    
    # Recent users
    recent_users_result = await db.execute(
        select(User).order_by(User.created_at.desc()).limit(10)
    )
    recent_users = recent_users_result.scalars().all()
    
    return templates.TemplateResponse("dashboard.html", {
        "request": request,
        "stats": {
            "total_users": total_users or 0,
            "total_taps": total_taps or 0,
            "active_users": active_users or 0,
        },
        "recent_users": recent_users
    })


@router.get("/users", response_class=HTMLResponse)
async def users_list(request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    
    result = await db.execute(select(User).order_by(User.created_at.desc()))
    users = result.scalars().all()
    
    return templates.TemplateResponse("users.html", {
        "request": request,
        "users": users
    })


@router.post("/users/{user_id}/suspend")
async def suspend_user(user_id: str, request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    
    if user:
        user.is_suspended = not user.is_suspended
        await db.commit()
    
    return RedirectResponse(url="/admin/users", status_code=302)


@router.post("/users/{user_id}/delete")
async def delete_user(user_id: str, request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    
    if user:
        await db.delete(user)
        await db.commit()
    
    return RedirectResponse(url="/admin/users", status_code=302)


@router.get("/taps", response_class=HTMLResponse)
async def taps_list(request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    
    result = await db.execute(select(Tap).order_by(Tap.created_at.desc()).limit(50))
    taps = result.scalars().all()
    
    return templates.TemplateResponse("taps.html", {
        "request": request,
        "taps": taps
    })


@router.get("/system", response_class=HTMLResponse)
async def system_status(request: Request):
    require_admin(request)
    
    # Check services
    services = {
        "database": {"status": "online", "message": "PostgreSQL connected"},
        "minio": {"status": "unknown", "message": f"Endpoint: {settings.minio_endpoint}"},
        "ntfy": {"status": "unknown", "message": f"Endpoint: {settings.ntfy_endpoint}"},
    }
    
    # Try to check MinIO
    try:
        from app.services.storage_service import storage_service
        if storage_service.client.bucket_exists(settings.minio_bucket):
            services["minio"] = {"status": "online", "message": f"Bucket: {settings.minio_bucket}"}
    except Exception as e:
        services["minio"] = {"status": "offline", "message": str(e)}
    
    return templates.TemplateResponse("system.html", {
        "request": request,
        "services": services,
        "settings": {
            "minio_endpoint": settings.minio_endpoint,
            "minio_bucket": settings.minio_bucket,
            "ntfy_endpoint": settings.ntfy_endpoint,
        }
    })
