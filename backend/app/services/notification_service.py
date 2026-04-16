import httpx
from typing import Optional

from app.config import get_settings

settings = get_settings()


class NotificationService:
    def __init__(self):
        self.ntfy_endpoint = settings.ntfy_endpoint
    
    async def _send_ntfy(
        self,
        topic: str,
        title: str,
        message: str,
        priority: int = 3,
        tags: Optional[list] = None
    ):
        """Send notification via ntfy."""
        try:
            headers = {
                "Title": title,
                "Priority": str(priority),
            }
            if tags:
                headers["Tags"] = ",".join(tags)
            
            async with httpx.AsyncClient() as client:
                await client.post(
                    f"{self.ntfy_endpoint}/{topic}",
                    content=message,
                    headers=headers
                )
        except Exception as e:
            print(f"ntfy notification error: {e}")
    
    async def send_new_tap_notification(
        self, 
        recipient_id: str, 
        sender_name: str,
        tap_preview: str
    ):
        """Send push notification for new tap."""
        preview = tap_preview[:50] + "..." if len(tap_preview) > 50 else tap_preview
        await self._send_ntfy(
            topic=f"voicetap-{recipient_id}",
            title=f"New Tap from {sender_name}",
            message=preview,
            priority=4,
            tags=["speech_balloon", "voicetap"]
        )
    
    async def send_friend_request_notification(
        self,
        recipient_id: str,
        sender_name: str
    ):
        """Send push notification for friend request."""
        await self._send_ntfy(
            topic=f"voicetap-{recipient_id}",
            title="Friend Request",
            message=f"{sender_name} wants to connect with you",
            priority=3,
            tags=["wave", "friend"]
        )
    
    async def send_tap_expiring_notification(
        self,
        recipient_id: str,
        sender_name: str,
        hours_remaining: int
    ):
        """Send reminder that tap is about to expire."""
        await self._send_ntfy(
            topic=f"voicetap-{recipient_id}",
            title="Tap Expiring Soon",
            message=f"Tap from {sender_name} expires in {hours_remaining} hours",
            priority=4,
            tags=["hourglass", "warning"]
        )


notification_service = NotificationService()
