-- Completed appointments only. Revenue and AOV are computed on completed
-- appointments because cancelled / no-show / scheduled rows still carry full
-- revenue in the raw data, which is not real revenue.
select *
from {{ ref('stg_medspa__appointments') }}
where is_completed
