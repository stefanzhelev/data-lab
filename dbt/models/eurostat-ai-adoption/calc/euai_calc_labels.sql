-- Labels for the codes the marts show: indicators, size classes, sectors and groups of individuals.
-- Eurostat's indicator labels open with "Enterprises using AI technologies ..." (or "Enterprises using
-- machine learning ..."), "Enterprises do not use AI technologies, because ..." or "Use of generative AI
-- tools: ..."; short_label drops the opening (and capitalises what's left) for chart axes.
with trimmed as (
    select
        dimension,
        code,
        label,
        trim(regexp_replace(
            label,
            '^(Enterprises using AI technologies( for)?|Enterprises using|Enterprises do not use AI technologies, because( of)?|Use of generative AI tools:)',
            ''
        )) as rest
    from {{ ref('euai_src_codelists') }}
    where dimension in ('indic_is', 'size_emp', 'nace_r2', 'ind_type', 'unit')
)

select
    dimension,
    code,
    label,
    upper(left(rest, 1)) || substr(rest, 2) as short_label
from trimmed
