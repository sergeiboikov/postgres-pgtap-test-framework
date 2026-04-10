--liquibase formatted sql
--changeset u_lab.put_item runAlways:true runOnChange:true splitStatements:false stripComments:false

create or replace function u_lab.put_item(
  p_name text,
  p_sell_in integer,
  p_quality integer
)
returns void
language plpgsql
as $function$
begin
  insert into lab.item (name, sell_in, quality)
  values (p_name, p_sell_in, p_quality)
  on conflict (name) do update
     set sell_in = excluded.sell_in,
         quality = excluded.quality;
end;
$function$
;
