-- The EU and its 27 member states, with short names for charts (Eurostat's codes: EL is Greece).
SELECT * FROM (VALUES
    ('EU27_2020', 'EU-27', false),
    ('AT', 'Austria', true), ('BE', 'Belgium', true), ('BG', 'Bulgaria', true), ('HR', 'Croatia', true),
    ('CY', 'Cyprus', true), ('CZ', 'Czechia', true), ('DK', 'Denmark', true), ('EE', 'Estonia', true),
    ('FI', 'Finland', true), ('FR', 'France', true), ('DE', 'Germany', true), ('EL', 'Greece', true),
    ('HU', 'Hungary', true), ('IE', 'Ireland', true), ('IT', 'Italy', true), ('LV', 'Latvia', true),
    ('LT', 'Lithuania', true), ('LU', 'Luxembourg', true), ('MT', 'Malta', true), ('NL', 'Netherlands', true),
    ('PL', 'Poland', true), ('PT', 'Portugal', true), ('RO', 'Romania', true), ('SK', 'Slovakia', true),
    ('SI', 'Slovenia', true), ('ES', 'Spain', true), ('SE', 'Sweden', true)
) AS t(geo, country, member)
