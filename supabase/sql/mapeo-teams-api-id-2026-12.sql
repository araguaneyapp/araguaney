-- Mapeo 2026-12: IDs nuevos de la API para los 36 equipos de Champions + liga 572.
update public.tournaments set api_league_id = 572 where id = 2;

with m(nombre, api_id) as (values
  ('AEK Athens', 1024),
  ('Arsenal', 104),
  ('Aston Villa', 109),
  ('Atlético de Madrid', 134),
  ('Barcelona', 132),
  ('Bayern München', 331),
  ('Bodø/Glimt', 1978),
  ('Borussia Dortmund', 341),
  ('Club Brugge', 1169),
  ('Como', 6117),
  ('Fenerbahçe', 946),
  ('Feyenoord', 691),
  ('Galatasaray', 945),
  ('Inter', 224),
  ('LASK', 1743),
  ('Lens', 481),
  ('Lille', 478),
  ('Liverpool', 108),
  ('Manchester City', 110),
  ('Manchester United', 105),
  ('Napoli', 234),
  ('PSV', 725),
  ('Paris Saint-Germain', 480),
  ('Porto', 887),
  ('RB Leipzig', 7171),
  ('Real Betis', 146),
  ('Real Madrid', 131),
  ('Roma', 225),
  ('Sabah', 50201),
  ('Shakhtar Donetsk', 1955),
  ('Slavia Praha', 1789),
  ('Slovan Bratislava', 2112),
  ('Sporting CP', 890),
  ('Stuttgart', 338),
  ('Viking', 1980),
  ('Villarreal', 133)
)
update public.teams t
set api_id = m.api_id
from m
where t.nombre = m.nombre and t.tournament_id = 2;
