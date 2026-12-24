import asyncio
from datetime import datetime, timezone
from typing import Any
import uuid


class AsyncPubSubBroker:
    """In-process asynchronous Pub/Sub message broker (Redis Pub/Sub compatible pattern)."""

    def __init__(self) -> None:
        self._topics: dict[str, list[asyncio.Queue[dict[str, Any]]]] = {}
        self.published_events: list[dict[str, Any]] = []
        self.consumed_events: list[dict[str, Any]] = []
        self._consumer_task: asyncio.Task[None] | None = None

    def subscribe(self, topic: str) -> asyncio.Queue[dict[str, Any]]:
        queue: asyncio.Queue[dict[str, Any]] = asyncio.Queue()
        self._topics.setdefault(topic, []).append(queue)
        return queue

    async def publish(self, topic: str, event_type: str, payload: dict[str, Any]) -> dict[str, Any]:
        event = {
            "event_id": str(uuid.uuid4()),
            "topic": topic,
            "event_type": event_type,
            "payload": payload,
            "published_at": datetime.now(timezone.utc).isoformat(),
            "status": "published",
        }
        self.published_events.append(event)
        for queue in self._topics.get(topic, []):
            await queue.put(event)
        return event

    async def start_consumer(self, topic: str = "nexapos.events") -> None:
        if self._consumer_task is not None and not self._consumer_task.done():
            return
        queue = self.subscribe(topic)

        async def _consume_loop() -> None:
            while True:
                event = await queue.get()
                try:
                    # Simulate async background processing (audit/sync/notification)
                    await asyncio.sleep(0.01)
                    consumed_record = {
                        **event,
                        "status": "consumed",
                        "processed_at": datetime.now(timezone.utc).isoformat(),
                    }
                    self.consumed_events.append(consumed_record)
                finally:
                    queue.task_done()

        self._consumer_task = asyncio.create_task(_consume_loop())

    async def stop_consumer(self) -> None:
        if self._consumer_task is not None:
            self._consumer_task.cancel()
            try:
                await self._consumer_task
            except asyncio.CancelledError:
                pass
            self._consumer_task = None


broker = AsyncPubSubBroker()
