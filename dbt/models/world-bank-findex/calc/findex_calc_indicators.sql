-- The indicators this pipeline models, each with a theme and a short label for charts: of the
-- database's ~430 columns, ~270 are in the glossary (the rest, mostly shares of a sub-population such
-- as wage earners, are not described, and left out); these ~30 are its headline measures of accounts,
-- payments, saving, borrowing, financial resilience and, new in 2025, phones and the internet. The
-- glossary adds the full name and definition.
with picked as (
    select *
    from (values
        -- account: having one, and of which kind
        ('account', 1, 'account_t_d', 'Account'),
        ('account', 2, 'fiaccount_t_d', 'Bank or similar financial institution account'),
        ('account', 3, 'mobileaccount_t_d', 'Mobile money account'),
        ('account', 4, 'inactive_t_d', 'Inactive account'),
        -- payments
        ('payments', 1, 'g20_any', 'Made or received a digital payment'),
        ('payments', 2, 'g20_made', 'Made a digital payment'),
        ('payments', 3, 'g20_received', 'Received a digital payment'),
        ('payments', 4, 'merchant_pay', 'Paid a merchant digitally'),
        ('payments', 5, 'fin2_t_d', 'Used a debit card'),
        ('payments', 6, 'fin22g', 'Used a credit card'),
        ('payments', 7, 'fin26a', 'Paid bills by phone or online'),
        ('payments', 8, 'fin26b', 'Bought something online'),
        ('payments', 9, 'fing2p_acc', 'Received government payments into an account'),
        ('payments', 10, 'fin32_acc', 'Received wages into an account'),
        -- saving
        ('saving', 1, 'save_any_t_d', 'Saved any money'),
        ('saving', 2, 'fin17a_17a1_d', 'Saved in an account'),
        ('saving', 3, 'fin17c', 'Saved in a savings club or with someone'),
        ('saving', 4, 'fin17f', 'Saved for old age'),
        -- borrowing
        ('borrowing', 1, 'borrow_any_t_d', 'Borrowed any money'),
        ('borrowing', 2, 'fin22a_22a1_22g_d', 'Borrowed from a bank, card or mobile money'),
        ('borrowing', 3, 'fin22b', 'Borrowed from family or friends'),
        ('borrowing', 4, 'fin22c', 'Borrowed from a savings club'),
        -- resilience: emergency funds equal to 1/20 of national income per capita, in 30 days
        ('resilience', 1, 'fin24aND', 'Emergency funds: not difficult'),
        ('resilience', 2, 'fin24aSD', 'Emergency funds: somewhat difficult'),
        ('resilience', 3, 'fin24aVD', 'Emergency funds: very difficult'),
        ('resilience', 4, 'fin24aN', 'Emergency funds: not possible'),
        ('resilience', 5, 'fin45d', 'Most worried about monthly bills'),
        -- connectivity: the 2025 edition's new questions
        ('connectivity', 1, 'con1', 'Owns a mobile phone'),
        ('connectivity', 2, 'con9a', 'Main phone is a smartphone'),
        ('connectivity', 3, 'internet', 'Used the internet in the past 3 months')
    ) as t(theme, theme_order, indicator, label)
)
select
    p.theme,
    p.theme_order,
    p.indicator,
    p.label,
    g.findex_code,
    g.name,
    g.definition
from picked as p
left join {{ ref('findex_src_glossary') }} as g using (indicator)
