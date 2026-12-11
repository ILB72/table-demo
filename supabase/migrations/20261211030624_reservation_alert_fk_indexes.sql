create index reservation_alerts_opening_id
  on public.reservation_alerts(opening_id);
create index reservation_openings_created_by
  on public.reservation_openings(created_by);
