{% macro performance_band(value, high, avg, low, higher_is_better) %}
    case
        when {{ value }} is null or {{ high }} is null then null
        when {{ higher_is_better }} then
            case
                when {{ value }} >= {{ high }} then 'High'
                when {{ value }} >= {{ avg }}  then 'Average'
                when {{ value }} >= {{ low }}  then 'Low'
                else 'Below'
            end
        else
            case
                when {{ value }} <= {{ high }} then 'High'
                when {{ value }} <= {{ avg }}  then 'Average'
                when {{ value }} <= {{ low }}  then 'Low'
                else 'Below'
            end
    end
{% endmacro %}
