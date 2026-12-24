import random
from locust import HttpUser, between, task


class NexaPosApiUser(HttpUser):
    wait_time = between(0.3, 1.0)
    token: str = ""
    created_product_ids: list[str] = []

    def on_start(self):
        self.created_product_ids = []
        resp = self.client.post(
            "/api/auth/login",
            json={"username": "owner", "password": "owner123"},
            name="POST /api/auth/login",
        )
        if resp.status_code == 200:
            self.token = resp.json().get("access_token", "")

    def _headers(self) -> dict[str, str]:
        return {"Authorization": f"Bearer {self.token}"}

    @task(4)
    def get_products(self):
        self.client.get(
            "/api/products",
            headers=self._headers(),
            name="GET /api/products",
        )

    @task(2)
    def create_transaction(self):
        target_id = self.created_product_ids[-1] if self.created_product_ids else "prod-3"
        self.client.post(
            "/api/transactions",
            headers=self._headers(),
            json={
                "product_id": target_id,
                "quantity": 1,
                "payment_method": random.choice(["cash", "qris"]),
                "customer_name": "Locust Tester",
            },
            name="POST /api/transactions",
        )

    @task(1)
    def create_and_update_product(self):
        create_resp = self.client.post(
            "/api/products",
            headers=self._headers(),
            json={
                "product_name": f"Item Uji {random.randint(100, 999)}",
                "category": "barang",
                "selling_price": 50000,
                "stock": 200,
                "unit": "pcs",
            },
            name="POST /api/products",
        )
        if create_resp.status_code == 201:
            pid = create_resp.json()["data"]["id"]
            self.created_product_ids.append(pid)
            self.client.patch(
                f"/api/products/{pid}/stock",
                headers=self._headers(),
                json={"stock": 150},
                name="PATCH /api/products/{id}/stock",
            )

    @task(1)
    def get_events(self):
        self.client.get(
            "/api/events",
            headers=self._headers(),
            name="GET /api/events",
        )
