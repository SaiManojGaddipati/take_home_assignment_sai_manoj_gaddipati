{% macro parse_threshold(col) %}
    case
        when contains({{ col }}, '%')
            then try_to_double(replace({{ col }}, '%', '')) / 100.0
        else try_to_double({{ col }}::string)
    end
{% endmacro %}
