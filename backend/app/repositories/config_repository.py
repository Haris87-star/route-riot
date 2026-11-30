"""
Route Riot - System Configuration Repository
"""

from typing import Optional
from datetime import datetime, timezone
from sqlalchemy.orm import Session
from sqlalchemy import select
from backend.app.models.config import SystemConfig


class ConfigRepository:
    def get_config(self, db: Session, key: str) -> Optional[str]:
        stmt = select(SystemConfig).where(SystemConfig.key == key)
        rec = db.scalars(stmt).first()
        return rec.value if rec else None

    def set_config(self, db: Session, key: str, value: str, description: Optional[str] = None) -> SystemConfig:
        stmt = select(SystemConfig).where(SystemConfig.key == key)
        rec = db.scalars(stmt).first()
        now = datetime.now(timezone.utc)
        if rec:
            rec.value = value
            if description:
                rec.description = description
            rec.updated_at = now
        else:
            rec = SystemConfig(key=key, value=value, description=description, updated_at=now)
            db.add(rec)
        db.flush()
        db.refresh(rec)
        return rec


config_repo = ConfigRepository()
