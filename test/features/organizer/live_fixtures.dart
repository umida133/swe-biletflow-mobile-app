import 'dart:convert';

/// Responses recorded from the live backend (organizer demo account).

/// `GET /events/{id}/analytics?bucket=hour`.
final liveAnalyticsJson = jsonDecode(r'''
{
 "event_id": "ae7d9c4b-db27-4022-9f85-a00f4b05b9ef",
 "capacity": {
  "capacity": 300,
  "sold": 3,
  "reserved": 0,
  "remaining": 297,
  "sold_percent": 1.0
 },
 "revenue": {
  "currency": "KZT",
  "gross_minor": 0,
  "discounts_minor": 0,
  "refunds_minor": 0,
  "net_minor": 0,
  "is_simulated": true
 },
 "sales_over_time": [
  {
   "bucket_start": "2026-11-26T01:00:00+05:00",
   "tickets": 6,
   "revenue_minor": 0
  }
 ],
 "by_ticket_type": [
  {
   "ticket_type_id": "653bc51b-6342-41f4-891b-1ac84222acf5",
   "name": "Standard",
   "sold": 0,
   "revenue_minor": 0,
   "refunded": 0,
   "checked_in": 0
  },
  {
   "ticket_type_id": "14d4f20c-f786-4fe0-b61c-a3220f65ffd6",
   "name": "VIP",
   "sold": 0,
   "revenue_minor": 0,
   "refunded": 0,
   "checked_in": 0
  },
  {
   "ticket_type_id": "91837556-b9b4-47cd-9e84-c5ab5f7c6012",
   "name": "Student (free)",
   "sold": 3,
   "revenue_minor": 0,
   "refunded": 0,
   "checked_in": 0
  }
 ],
 "by_campaign": [
  {
   "campaign_id": "901f2ac2-95bb-489f-933d-bf0b5a38e144",
   "name": "Launch -10%",
   "code": "DEMO10",
   "redemptions": 0,
   "discount_minor": 0,
   "revenue_minor": 0
  },
  {
   "campaign_id": "ec8d86ae-405b-441d-959b-54aadacc2ff6",
   "name": "Live renamed",
   "code": "LIVE32149",
   "redemptions": 0,
   "discount_minor": 0,
   "revenue_minor": 0
  },
  {
   "campaign_id": "29459ea9-cae6-42f3-adeb-15f9d5e85077",
   "name": "Live renamed",
   "code": "LIVE41435",
   "redemptions": 0,
   "discount_minor": 0,
   "revenue_minor": 0
  },
  {
   "campaign_id": "ccc2ba62-9afa-4419-9d0b-4d6015ffd829",
   "name": "Live renamed",
   "code": "LIVE46784",
   "redemptions": 0,
   "discount_minor": 0,
   "revenue_minor": 0
  }
 ],
 "attendance": {
  "issued": 3,
  "checked_in": 0,
  "checked_in_percent": 0.0,
  "no_show_percent": null
 }
}
''') as Map<String, dynamic>;

/// `GET /events/{id}/timeline?action_type=order&limit=3`.
final liveTimelineJson = jsonDecode(r'''
{
 "items": [
  {
   "id": "3f643618-226c-4434-b7e9-64d51f26279d",
   "occurred_at": "2026-11-25T20:57:26.627439Z",
   "action_type": "order.paid",
   "entity_type": "order",
   "entity_id": "d81ee610-db4d-4a2c-aec2-807c982ee099",
   "description": "Free registration completed",
   "actor_id": "1ec894c1-9a80-45ce-8830-7e78c316652a",
   "actor_name": "Demo Attendee",
   "metadata": {
    "total_minor": 0
   }
  },
  {
   "id": "b959bb6a-e561-45db-9e41-037bdb81424e",
   "occurred_at": "2026-11-25T20:57:26.626365Z",
   "action_type": "order.created",
   "entity_type": "order",
   "entity_id": "d81ee610-db4d-4a2c-aec2-807c982ee099",
   "description": "Order created: 1 ticket(s), total 0 \u20b8",
   "actor_id": "1ec894c1-9a80-45ce-8830-7e78c316652a",
   "actor_name": "Demo Attendee",
   "metadata": {
    "items": {
     "91837556-b9b4-47cd-9e84-c5ab5f7c6012": 1
    },
    "total_minor": 0,
    "discount_minor": 0
   }
  },
  {
   "id": "c671bd2d-4538-441a-93c3-713a3654000a",
   "occurred_at": "2026-11-25T20:57:26.590308Z",
   "action_type": "order.cancelled",
   "entity_type": "order",
   "entity_id": "90e4c0e6-053d-47f4-9db1-35ccd593455b",
   "description": "Free registration cancelled, 1 ticket(s) cancelled",
   "actor_id": "1ec894c1-9a80-45ce-8830-7e78c316652a",
   "actor_name": "Demo Attendee",
   "metadata": {
    "ticket_ids": [
     "26631839-6d75-442d-852d-22239b7d2a08"
    ]
   }
  }
 ],
 "total": 15,
 "limit": 3,
 "offset": 0
}
''') as Map<String, dynamic>;
