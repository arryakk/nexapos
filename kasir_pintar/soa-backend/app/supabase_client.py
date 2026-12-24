import os
from pathlib import Path
from typing import Any

import httpx


def _load_env_file() -> dict[str, str]:
    env_vars: dict[str, str] = {}
    candidates = [
        Path(__file__).resolve().parents[2] / ".env",  # kasir_pintar/.env
        Path(__file__).resolve().parents[1] / ".env",  # soa-backend/.env
    ]
    for path in candidates:
        if path.exists():
            for raw_line in path.read_text(encoding="utf-8").splitlines():
                line = raw_line.strip()
                if not line or line.startswith("#") or "=" not in line:
                    continue
                k, v = line.split("=", 1)
                env_vars[k.strip()] = v.strip().strip('"').strip("'")
            break
    return env_vars


class SupabaseGatewayClient:
    """Async client untuk menghubungkan SOA Gateway ke Supabase Auth & PostgREST."""

    def __init__(self) -> None:
        file_env = _load_env_file()
        self.url = (os.getenv("SUPABASE_URL") or file_env.get("SUPABASE_URL") or "").rstrip("/")
        self.anon_key = os.getenv("SUPABASE_ANON_KEY") or file_env.get("SUPABASE_ANON_KEY") or ""

    @property
    def is_configured(self) -> bool:
        return bool(self.url and self.anon_key)

    def _headers(self, user_jwt: str | None = None) -> dict[str, str]:
        token = user_jwt or self.anon_key
        return {
            "apikey": self.anon_key,
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
            "Prefer": "return=representation",
        }

    async def sign_in(self, email: str, password: str) -> dict[str, Any]:
        async with httpx.AsyncClient(timeout=10.0) as client:
            auth_resp = await client.post(
                f"{self.url}/auth/v1/token?grant_type=password",
                headers={"apikey": self.anon_key, "Content-Type": "application/json"},
                json={"email": email, "password": password},
            )
            if auth_resp.status_code != 200:
                raise ValueError("Email atau password Supabase salah.")
            auth_data = auth_resp.json()
            sb_token = auth_data["access_token"]
            user_id = auth_data["user"]["id"]

            prof_resp = await client.get(
                f"{self.url}/rest/v1/profiles",
                headers=self._headers(sb_token),
                params={"id": f"eq.{user_id}", "select": "id,role,store_id,full_name"},
            )
            profiles = prof_resp.json() if prof_resp.status_code == 200 else []
            profile = profiles[0] if profiles else {}
            return {
                "sb_token": sb_token,
                "user_id": user_id,
                "role": profile.get("role", "customer"),
                "store_id": profile.get("store_id"),
                "full_name": profile.get("full_name", email),
            }

    async def list_products(self, sb_token: str, store_id: str) -> list[dict[str, Any]]:
        async with httpx.AsyncClient(timeout=10.0) as client:
            resp = await client.get(
                f"{self.url}/rest/v1/products",
                headers=self._headers(sb_token),
                params={
                    "store_id": f"eq.{store_id}",
                    "is_active": "eq.true",
                    "order": "product_name.asc",
                },
            )
            resp.raise_for_status()
            return resp.json()

    async def create_product(
        self, sb_token: str, store_id: str, data: dict[str, Any]
    ) -> dict[str, Any]:
        payload = {**data, "store_id": store_id, "is_active": True}
        async with httpx.AsyncClient(timeout=10.0) as client:
            resp = await client.post(
                f"{self.url}/rest/v1/products",
                headers=self._headers(sb_token),
                json=payload,
            )
            resp.raise_for_status()
            rows = resp.json()
            return rows[0] if isinstance(rows, list) and rows else rows

    async def update_product(
        self, sb_token: str, store_id: str, product_id: str, data: dict[str, Any]
    ) -> dict[str, Any] | None:
        async with httpx.AsyncClient(timeout=10.0) as client:
            resp = await client.patch(
                f"{self.url}/rest/v1/products",
                headers=self._headers(sb_token),
                params={"id": f"eq.{product_id}", "store_id": f"eq.{store_id}"},
                json=data,
            )
            resp.raise_for_status()
            rows = resp.json()
            return rows[0] if isinstance(rows, list) and rows else None

    async def soft_delete_product(
        self, sb_token: str, store_id: str, product_id: str
    ) -> dict[str, Any] | None:
        return await self.update_product(sb_token, store_id, product_id, {"is_active": False})

    async def list_transactions(self, sb_token: str, store_id: str) -> list[dict[str, Any]]:
        async with httpx.AsyncClient(timeout=10.0) as client:
            resp = await client.get(
                f"{self.url}/rest/v1/transactions",
                headers=self._headers(sb_token),
                params={
                    "store_id": f"eq.{store_id}",
                    "order": "created_at.desc",
                    "limit": "50",
                },
            )
            resp.raise_for_status()
            return resp.json()

    async def create_pos_transaction(
        self,
        sb_token: str,
        store_id: str,
        cashier_name: str,
        product: dict[str, Any],
        quantity: float,
        payment_method: str,
        customer_name: str | None,
        tx_number: str,
    ) -> str:
        price = float(product.get("selling_price", 0))
        cost = float(product.get("purchase_price", 0))
        total = price * quantity
        params = {
            "p_store_id": store_id,
            "p_transaction_number": tx_number,
            "p_cashier_name": cashier_name,
            "p_customer_name": customer_name,
            "p_subtotal": total,
            "p_discount": 0,
            "p_delivery_fee": 0,
            "p_total": total,
            "p_payment_amount": total,
            "p_change_amount": 0,
            "p_payment_method": payment_method,
            "p_transaction_status": "completed",
            "p_transaction_note": "Via SOA Gateway",
            "p_qris_proof_url": None,
            "p_order_type": "dine-in",
            "p_driver_id": None,
            "p_driver_name": None,
            "p_delivery_address": None,
            "p_delivery_phone": None,
            "p_items": [
                {
                    "product_id": product["id"],
                    "product_name": product["product_name"],
                    "product_category": product.get("category", "barang"),
                    "unit": product.get("unit", "pcs"),
                    "quantity": quantity,
                    "original_price": price,
                    "price": price,
                    "cost_price": cost,
                    "subtotal": total,
                    "rental_info": None,
                }
            ],
        }
        async with httpx.AsyncClient(timeout=10.0) as client:
            resp = await client.post(
                f"{self.url}/rest/v1/rpc/create_pos_transaction",
                headers=self._headers(sb_token),
                json=params,
            )
            resp.raise_for_status()
            return str(resp.json())


supabase_gateway = SupabaseGatewayClient()
