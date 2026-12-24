from datetime import datetime, timezone
from typing import Any
import uuid


class NexaPosStore:
    """In-memory data store untuk layanan SOA NexaPos."""

    def __init__(self) -> None:
        self.products: dict[str, dict[str, Any]] = {
            "prod-1": {
                "id": "prod-1",
                "product_name": "PC Gaming i9 Gen 12",
                "category": "barang",
                "selling_price": 12000000,
                "stock": 10,
                "unit": "pcs",
                "updated_at": datetime.now(timezone.utc).isoformat(),
            },
            "prod-2": {
                "id": "prod-2",
                "product_name": "Keyboard Mechanical RGB",
                "category": "barang",
                "selling_price": 450000,
                "stock": 25,
                "unit": "pcs",
                "updated_at": datetime.now(timezone.utc).isoformat(),
            },
            "prod-3": {
                "id": "prod-3",
                "product_name": "Jasa Install Ulang & Service",
                "category": "jasa",
                "selling_price": 150000,
                "stock": 999,
                "unit": "jasa",
                "updated_at": datetime.now(timezone.utc).isoformat(),
            },
        }
        self.transactions: list[dict[str, Any]] = []

    def create_product(self, data: dict[str, Any]) -> dict[str, Any]:
        pid = f"prod-{uuid.uuid4().hex[:8]}"
        record = {
            "id": pid,
            "product_name": data["product_name"],
            "category": data.get("category", "barang"),
            "selling_price": data["selling_price"],
            "stock": data.get("stock", 0),
            "unit": data.get("unit", "pcs"),
            "updated_at": datetime.now(timezone.utc).isoformat(),
        }
        self.products[pid] = record
        return record

    def update_product(self, pid: str, data: dict[str, Any]) -> dict[str, Any] | None:
        existing = self.products.get(pid)
        if not existing:
            return None
        updated = {
            **existing,
            "product_name": data["product_name"],
            "category": data.get("category", existing["category"]),
            "selling_price": data["selling_price"],
            "stock": data.get("stock", existing["stock"]),
            "unit": data.get("unit", existing["unit"]),
            "updated_at": datetime.now(timezone.utc).isoformat(),
        }
        self.products[pid] = updated
        return updated

    def delete_product(self, pid: str) -> dict[str, Any] | None:
        return self.products.pop(pid, None)


store = NexaPosStore()
