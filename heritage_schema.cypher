// 경주 문화유산 스키마 v1 초안 — heritage_ontology.ttl 기준 (역량 질문 5개)
// 아래 제약·인덱스와 CQ 질의는 Neo4j에서 아직 돌려 보지 않았다. 적재 뒤 CQ 질의 결과를 heritage_preprocess.py 점검 출력과 맞춰 본다.
CREATE CONSTRAINT heritage_key     IF NOT EXISTS FOR (n:Heritage)     REQUIRE n.heritage_id IS UNIQUE;
CREATE CONSTRAINT designation_key  IF NOT EXISTS FOR (n:Designation)  REQUIRE n.kind_name IS UNIQUE;
CREATE CONSTRAINT type_key         IF NOT EXISTS FOR (n:HeritageType) REQUIRE n.type_id IS UNIQUE;
CREATE CONSTRAINT organization_key IF NOT EXISTS FOR (n:Organization) REQUIRE n.org_id IS UNIQUE;
CREATE CONSTRAINT era_key          IF NOT EXISTS FOR (n:Era)          REQUIRE n.era_id IS UNIQUE;
CREATE CONSTRAINT site_key         IF NOT EXISTS FOR (n:Site)         REQUIRE n.site_id IS UNIQUE;
CREATE CONSTRAINT person_key       IF NOT EXISTS FOR (n:Person)       REQUIRE n.person_id IS UNIQUE;
CREATE CONSTRAINT event_key        IF NOT EXISTS FOR (n:Event)        REQUIRE n.event_id IS UNIQUE;
CREATE CONSTRAINT activity_key     IF NOT EXISTS FOR (n:Activity)     REQUIRE n.activity_id IS UNIQUE;
CREATE INDEX heritage_no     IF NOT EXISTS FOR (n:Heritage) ON (n.no);
CREATE INDEX person_name     IF NOT EXISTS FOR (n:Person) ON (n.person_name);
CREATE INDEX site_name       IF NOT EXISTS FOR (n:Site) ON (n.site_name);
CREATE INDEX organization_nm IF NOT EXISTS FOR (n:Organization) ON (n.org_name);

// ── 관계 (CSV → 관계)
// heritages.csv      kind_name → (Heritage)-[:HAS_DESIGNATION]->(Designation)
//                    type_id   → (Heritage)-[:OF_TYPE]->(HeritageType)
//                    org_id    → (Heritage)-[:MANAGED_BY]->(Organization)
//                    era_id    → (Heritage)-[:FROM_ERA]->(Era)            (비어 있으면 관계 없음)
// heritage_site.csv  → (Heritage)-[:PART_OF_SITE {rule}]->(Site)
// sites.csv          heritage_id → (Site)-[:REPRESENTED_BY]->(Heritage)    (비어 있으면 관계 없음)
// heritage_person.csv→ (Heritage)-[:MENTIONS_PERSON {role_est, in_name, evidence}]->(Person)
// heritage_event.csv → (Heritage)-[:MENTIONS_EVENT]->(Event)
// heritage_ref.csv   → (Heritage)-[:MENTIONS_HERITAGE]->(Heritage)
// person_event.csv   → (Activity {activity_id, role_est, evidence})-[:IN_HERITAGE]->(Heritage),
//                      (Activity)-[:BY_PERSON]->(Person), (Activity)-[:DURING_EVENT]->(Event)

// ── CQ 질의
// CQ1 임진왜란·정유재란 때 의병으로 활동한 인물과 관련된 유산
MATCH (a:Activity {role_est:'의병'})-[:DURING_EVENT]->(e:Event), (a)-[:IN_HERITAGE]->(h:Heritage), (a)-[:BY_PERSON]->(p:Person)
WHERE e.event_name IN ['임진왜란','정유재란']
RETURN h.no AS no, h.name AS name, collect(DISTINCT p.person_name) AS persons ORDER BY toInteger(h.no);

// CQ2 천마총·금관총 출토 유물 중 국립경주박물관 관리 유산 — 출토지별·유형별
MATCH (s:Site)<-[:PART_OF_SITE]-(h:Heritage)-[:MANAGED_BY]->(:Organization {org_name:'국립경주박물관'}),
      (h)-[:OF_TYPE]->(t:HeritageType {gcode_name:'유물'})
WHERE s.site_name IN ['천마총','금관총']
RETURN s.site_name AS site, t.type_name AS type, count(h) AS n, collect(h.name) AS heritages ORDER BY site, n DESC;

// CQ3 시대 원문에 '통일신라'가 들어간 모든 유산을 종목별로 정리했을 때 가장 많은 종목은? (원문 조건이라 era_raw로 건다)
MATCH (h:Heritage)-[:HAS_DESIGNATION]->(d:Designation)
WHERE h.era_raw CONTAINS '통일신라'
RETURN d.kind_name AS designation, count(h) AS n ORDER BY n DESC LIMIT 1;

// CQ3-b 같은 조건 — 원문 시대 표기별·종목별 건수 (이전 문장의 질문)
MATCH (h:Heritage)-[:HAS_DESIGNATION]->(d:Designation)
WHERE h.era_raw CONTAINS '통일신라'
RETURN h.era_raw AS era_raw, d.kind_name AS designation, count(h) AS n ORDER BY n DESC, era_raw;

// CQ3-c 시대 노드로 푸는 같은 질문 — '원문'으로 묶인 것만 세야 위와 같다(99건). '연대 추정'을 넣으면 102건
MATCH (h:Heritage {era_basis:'원문'})-[:FROM_ERA]->(:Era {era_name:'통일신라시대'}), (h)-[:HAS_DESIGNATION]->(d:Designation)
RETURN d.kind_name AS designation, count(h) AS n ORDER BY n DESC;

// CQ4 문무왕이 건립을 시작하고 신문왕이 완성한 사찰 → 그 사찰의 석탑에서 발견된 유물 → 관리기관
MATCH (h:Heritage)-[:MENTIONS_PERSON {role_est:'건립·창건'}]->(:Person {person_name:'문무왕'}),
      (h)-[:MENTIONS_PERSON {role_est:'완성'}]->(:Person {person_name:'신문왕'}),
      (h)-[:PART_OF_SITE]->(site:Site)
MATCH (tower:Heritage)-[:PART_OF_SITE]->(site) WHERE tower.name CONTAINS '석탑'
MATCH (relic:Heritage)-[:MENTIONS_HERITAGE]->(tower), (relic)-[:OF_TYPE]->(:HeritageType {gcode_name:'유물'}), (relic)-[:MANAGED_BY]->(o:Organization)
RETURN DISTINCT site.site_name AS temple, tower.name AS tower, relic.name AS relic, o.org_name AS managed_by;

// CQ5 선덕여왕 특별전 — 선덕여왕이 나오는 유산과 연결 방식(역할)·근거 문장
MATCH (h:Heritage)-[m:MENTIONS_PERSON]->(:Person {person_name:'선덕여왕'})
RETURN h.no AS no, h.name AS name, m.role_est AS role, m.evidence AS evidence ORDER BY toInteger(h.no);
