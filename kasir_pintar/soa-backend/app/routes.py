from datetime import datetime, timezone
import uuid

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.security import HTTPBearer
from pydantic import BaseModel, Field

from .broker import broker
from .middleware import create_access_token
from .store import store
from .supabase_client import supabase_gateway

bearer_scheme = HTTPBearer(auto_error=False)
router = APIRouter(prefix="/api", dependencies=[Depends(bearer_scheme)])

DEMO_USERS = {
    "owner": ("owner123", "owner"),
    "admin": ("admin123", "admin"),
    "kasir": ("kasir123", "kasir"),
}


class LoginRequest(BaseModel):
    username: str
    password: str


class ProductCreate(BaseModel):
    product_name: str = Field(..., min_length=1)
    category: str = "barang"
    selling_price: float = Field(..., gt=0)
    stock: float = Field(default=0, ge=0)
    unit: str = "pcs"


class StockPatch(BaseModel):
    stock: float = Field(..., ge=0)


class TransactionCreate(BaseModel):
    product_id: str
    quantity: float = Field(..., gt=0)
    payment_method: str = "cash"
    customer_name: str | None = None


def _supabase_ctx(request: Request) -> tuple[str | None, str | None]:
    user = getattr(request.state, "user", {}) or {}
    return user.get("sb_token"), user.get("store_id")


@router.get("/health")
async def health_check(request: Request):
    return {
        "status": "ok",
        "service": "nexapos-soa-gateway",
        "http_version": request.scope.get("http_version", "1.1"),
        "supabase_configured": supabase_gateway.is_configured,
        "supabase_url": supabase_gateway.url if supabase_gateway.is_configured else None,
        "timestamp": datetime.now(timezone.utc).isoformat(),
    }


@router.post("/auth/login")
async def login(body: LoginRequest):
    # Jika input berupa email dan Supabase dikonfigurasi -> login langsung ke Supabase Auth
    if "@" in body.username and supabase_gateway.is_configured:
        try:
            sb = await supabase_gateway.sign_in(body.username.strip(), body.password)
        except ValueError as e:
            raise HTTPException(status_code=401, detail=str(e))
        token = create_access_token(
            username=sb["full_name"] or body.username.strip(),
            role=sb["role"],
            extra_claims={
                "sb_token": sb["sb_token"],
                "store_id": sb["store_id"],
                "user_id": sb["user_id"],
            },
        )
        return {
            "access_token": token,
            "token_type": "bearer",
            "role": sb["role"],
            "source": "supabase",
            "store_id": sb["store_id"],
        }

    # Fallback akun demo (untuk Locust load test & simulasi cepat)
    cred = DEMO_USERS.get(body.username)
    if not cred or cred[0] != body.password:
        raise HTTPException(status_code=401, detail="Username/email atau password salah.")
    token = create_access_token(username=body.username, role=cred[1])
    return {
        "access_token": token,
        "token_type": "bearer",
        "role": cred[1],
        "source": "demo",
    }


@router.get("/products")
async def list_products(request: Request):
    sb_token, store_id = _supabase_ctx(request)
    if sb_token and store_id and supabase_gateway.is_configured:
        rows = await supabase_gateway.list_products(sb_token, store_id)
        return {
            "source": "supabase",
            "http_version": request.scope.get("http_version", "1.1"),
            "count": len(rows),
            "data": rows,
        }

    return {
        "source": "local_cache",
        "http_version": request.scope.get("http_version", "1.1"),
        "count": len(store.products),
        "data": list(store.products.values()),
    }


@router.post("/products", status_code=201)
async def create_product(body: ProductCreate, request: Request):
    sb_token, store_id = _supabase_ctx(request)
    if sb_token and store_id and supabase_gateway.is_configured:
        product = await supabase_gateway.create_product(sb_token, store_id, body.model_dump())
    else:
        product = store.create_product(body.model_dump())

    event = await broker.publish(
        topic="nexapos.events",
        event_type="product.created",
        payload={"product_id": product["id"], "product_name": product["product_name"]},
    )
    return {"data": product, "event": event}


@router.put("/products/{product_id}")
async def update_product(product_id: str, body: ProductCreate, request: Request):
    sb_token, store_id = _supabase_ctx(request)
    if sb_token and store_id and supabase_gateway.is_configured:
        updated = await supabase_gateway.update_product(
            sb_token, store_id, product_id, body.model_dump()
        )
    else:
        updated = store.update_product(product_id, body.model_dump())

    if not updated:
        raise HTTPException(status_code=404, detail="Produk tidak ditemukan.")
    event = await broker.publish(
        topic="nexapos.events",
        event_type="product.updated",
        payload={"product_id": product_id, "selling_price": updated["selling_price"]},
    )
    return {"data": updated, "event": event}


@router.patch("/products/{product_id}/stock")
async def patch_product_stock(product_id: str, body: StockPatch, request: Request):
    sb_token, store_id = _supabase_ctx(request)
    if sb_token and store_id and supabase_gateway.is_configured:
        updated = await supabase_gateway.update_product(
            sb_token, store_id, product_id, {"stock": body.stock}
        )
        if not updated:
            raise HTTPException(status_code=404, detail="Produk tidak ditemukan.")
    else:
        existing = store.products.get(product_id)
        if not existing:
            raise HTTPException(status_code=404, detail="Produk tidak ditemukan.")
        existing["stock"] = body.stock
        existing["updated_at"] = datetime.now(timezone.utc).isoformat()
        updated = existing

    event = await broker.publish(
        topic="nexapos.events",
        event_type="stock.updated",
        payload={"product_id": product_id, "stock": body.stock},
    )
    return {"data": updated, "event": event}


@router.delete("/products/{product_id}")
async def delete_product(product_id: str, request: Request):
    sb_token, store_id = _supabase_ctx(request)
    if sb_token and store_id and supabase_gateway.is_configured:
        removed = await supabase_gateway.soft_delete_product(sb_token, store_id, product_id)
    else:
        removed = store.delete_product(product_id)

    if not removed:
        raise HTTPException(status_code=404, detail="Produk tidak ditemukan.")
    event = await broker.publish(
        topic="nexapos.events",
        event_type="product.deleted",
        payload={"product_id": product_id, "product_name": removed["product_name"]},
    )
    return {"deleted": True, "product_id": product_id, "event": event}


@router.get("/transactions")
async def list_transactions(request: Request):
    sb_token, store_id = _supabase_ctx(request)
    if sb_token and store_id and supabase_gateway.is_configured:
        rows = await supabase_gateway.list_transactions(sb_token, store_id)
        return {"source": "supabase", "count": len(rows), "data": rows}

    return {
        "source": "local_cache",
        "count": len(store.transactions),
        "data": store.transactions,
    }


@router.post("/transactions", status_code=201)
async def create_transaction(body: TransactionCreate, request: Request):
    sb_token, store_id = _supabase_ctx(request)
    tx_number = f"TRX-{uuid.uuid4().hex[:8].upper()}"

    if sb_token and store_id and supabase_gateway.is_configured:
        products = await supabase_gateway.list_products(sb_token, store_id)
        product = next((p for p in products if p["id"] == body.product_id), None)
        if not product:
            raise HTTPException(status_code=404, detail="Produk tidak ditemukan di Supabase.")
        if product.get("category") == "barang" and float(product.get("stock", 0)) < body.quantity:
            raise HTTPException(status_code=400, detail="Stok produk tidak mencukupi.")

        tx_id = await supabase_gateway.create_pos_transaction(
            sb_token=sb_token,
            store_id=store_id,
            cashier_name=request.state.user.get("sub", "Kasir"),
            product=product,
            quantity=body.quantity,
            payment_method=body.payment_method,
            customer_name=body.customer_name,
            tx_number=tx_number,
        )
        total = float(product["selling_price"]) * body.quantity
        tx = {
            "id": tx_id,
            "transaction_number": tx_number,
            "product_id": product["id"],
            "product_name": product["product_name"],
            "quantity": body.quantity,
            "total": total,
            "payment_method": body.payment_method,
            "source": "supabase",
        }
    else:
        product = store.products.get(body.product_id)
        if not product:
            raise HTTPException(status_code=404, detail="Produk tidak ditemukan.")
        if product["category"] == "barang" and product["stock"] < body.quantity:
            raise HTTPException(status_code=400, detail="Stok produk tidak mencukupi.")
        if product["category"] == "barang":
            product["stock"] = max(0, product["stock"] - body.quantity)

        total = product["selling_price"] * body.quantity
        tx = {
            "id": str(uuid.uuid4()),
            "transaction_number": tx_number,
            "product_id": product["id"],
            "product_name": product["product_name"],
            "quantity": body.quantity,
            "total": total,
            "payment_method": body.payment_method,
            "customer_name": body.customer_name,
            "cashier": request.state.user.get("sub"),
            "created_at": datetime.now(timezone.utc).isoformat(),
            "source": "local_cache",
        }
        store.transactions.append(tx)

    event = await broker.publish(
        topic="nexapos.events",
        event_type="transaction.created",
        payload={
            "transaction_number": tx["transaction_number"],
            "total": tx["total"],
            "payment_method": body.payment_method,
        },
    )
    return {"data": tx, "event": event}


@router.get("/events")
async def list_events():
    return {
        "published_count": len(broker.published_events),
        "consumed_count": len(broker.consumed_events),
        "published_events": broker.published_events[-20:],
        "consumed_events": broker.consumed_events[-20:],
    }
