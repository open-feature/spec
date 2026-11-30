@hooks
Feature: Evaluation details through hooks

# This test suite contains scenarios to test the functionality of hooks.

  Background:
    Given a stable provider

  Scenario: Passes evaluation details to after and finally hooks
    Given a client with added hook
    And a boolean-flag with key "boolean-flag" and a fallback value "false"
    When the flag was evaluated with details
    Then the "before" hook should have been executed
    And the "after, finally" hooks should be called with evaluation details
      | data_type | key        | value        |
      | string    | flag_key   | boolean-flag |
      | boolean   | value      | true         |
      | string    | variant    | on           |
      | string    | reason     | STATIC       |
      | string    | error_code | null         |

  # errors
  Scenario: Flag not found
    Given a client with added hook
    And a string-flag with key "missing-flag" and a fallback value "uh-oh"
    When the flag was evaluated with details
    Then the "before" hook should have been executed
    And the "error" hook should have been executed
    And the "finally" hooks should be called with evaluation details
      | data_type | key        | value          |
      | string    | flag_key   | missing-flag   |
      | string    | value      | uh-oh          |
      | string    | variant    | null           |
      | string    | reason     | ERROR          |
      | string    | error_code | FLAG_NOT_FOUND |

  Scenario: Type error
    Given a client with added hook
    And a boolean-flag with key "wrong-flag" and a fallback value "false"
    When the flag was evaluated with details
    Then the "before" hook should have been executed
    And the "error" hook should have been executed
    And the "finally" hooks should be called with evaluation details
      | data_type | key        | value         |
      | string    | flag_key   | wrong-flag    |
      | boolean   | value      | false         |
      | string    | variant    | null          |
      | string    | reason     | ERROR         |
      | string    | error_code | TYPE_MISMATCH |

  @spec-4.4.8
  Scenario: Error in after hook
    Given a client with added hook
    And the "after" hook returns an error
    And a boolean-flag with key "boolean-flag" and a fallback value "false"
    When the flag was evaluated with details
    Then the "before" hook should have been executed
    And the "error" hook should have been executed
    And the "finally" hooks should be called with evaluation details
      | data_type | key        | value        |
      | string    | flag_key   | boolean-flag |
      | boolean   | value      | false        |
      | string    | variant    | null         |
      | string    | reason     | ERROR        |
      | string    | error_code | GENERAL      |

  # Evaluation context propagation between hook stages.
  # These scenarios apply to dynamic-context implementations.

  @hook-context-propagation @spec-4.3.4 @spec-4.3.5
  Scenario: Evaluation context accumulates across before hooks
    Given an invocation evaluation context with attributes
      | key    | value |
      | userId | 123   |
      | role   | guest |
    And a hook named "first" returning evaluation context attributes
      | key    | value  |
      | role   | member |
      | region | US     |
    And a hook named "second" returning evaluation context attributes
      | key        | value       |
      | role       | admin       |
      | department | engineering |
    When a successful flag evaluation is performed
    Then the "first" hook receives the following evaluation context in the "before" stage
      | key    | value |
      | userId | 123   |
      | role   | guest |
    And the "second" hook receives the following evaluation context in the "before" stage
      | key    | value  |
      | userId | 123    |
      | role   | member |
      | region | US     |
    And the provider receives the following evaluation context
      | key        | value       |
      | userId     | 123         |
      | role       | admin       |
      | region     | US          |
      | department | engineering |
    And all "after, finally" hooks receive the following evaluation context
      | key        | value       |
      | userId     | 123         |
      | role       | admin       |
      | region     | US          |
      | department | engineering |

  @hook-context-propagation @spec-4.3.5
  Scenario: Updated evaluation context is propagated after failed flag resolution
    Given an invocation evaluation context with attributes
      | key    | value |
      | userId | 123   |
    And a hook named "first" returning evaluation context attributes
      | key    | value |
      | region | US    |
    When a flag evaluation fails during resolution
    Then all "error, finally" hooks receive the following evaluation context
      | key    | value |
      | userId | 123   |
      | region | US    |
    And no "after" hooks should have been executed

  @hook-context-propagation @spec-4.3.4 @spec-4.3.5
  Scenario: A before hook returning nothing preserves the accumulated evaluation context
    Given an invocation evaluation context with attributes
      | key    | value |
      | userId | 123   |
    And a hook named "first" returning evaluation context attributes
      | key    | value |
      | region | US    |
    And a hook named "second" returning no evaluation context
    And a hook named "third" returning no evaluation context
    When a successful flag evaluation is performed
    Then the "second" hook receives the following evaluation context in the "before" stage
      | key    | value |
      | userId | 123   |
      | region | US    |
    And the "third" hook receives the following evaluation context in the "before" stage
      | key    | value |
      | userId | 123   |
      | region | US    |
    And the provider receives the following evaluation context
      | key    | value |
      | userId | 123   |
      | region | US    |
    And all "after, finally" hooks receive the following evaluation context
      | key    | value |
      | userId | 123   |
      | region | US    |

  @hook-context-propagation @spec-4.3.4 @spec-4.3.5
  Scenario: Previously returned evaluation context is preserved when a before hook fails
    Given an invocation evaluation context with attributes
      | key    | value |
      | userId | 123   |
    And a hook named "first" returning evaluation context attributes
      | key    | value |
      | region | US    |
    And a hook named "second" that fails during the "before" stage
    And a hook named "third" returning no evaluation context
    When a flag evaluation is attempted
    Then the "second" hook receives the following evaluation context in the "before" stage
      | key    | value |
      | userId | 123   |
      | region | US    |
    And the "third" hook should not have executed its "before" stage
    And all "error, finally" hooks receive the following evaluation context
      | key    | value |
      | userId | 123   |
      | region | US    |
    And no "after" hooks should have been executed
    And the provider should not have been invoked

  @hook-context-propagation @spec-4.3.5
  Scenario: Updated evaluation context is preserved when an after hook fails
    Given an invocation evaluation context with attributes
      | key    | value |
      | userId | 123   |
    And a hook named "first" returning evaluation context attributes
      | key    | value |
      | region | US    |
    And a hook named "second" that fails during the "after" stage
    When a flag evaluation is attempted
    Then the "second" hook receives the following evaluation context in the "after" stage
      | key    | value |
      | userId | 123   |
      | region | US    |
    And the "first" hook should not have executed its "after" stage
    And all "error, finally" hooks receive the following evaluation context
      | key    | value |
      | userId | 123   |
      | region | US    |

  @hook-context-propagation @spec-4.3.4 @spec-4.3.5
  Scenario: Hook evaluation context updates are isolated between evaluations
    Given an invocation evaluation context with attributes
      | key    | value |
      | userId | 123   |
    And a hook named "first" returning evaluation context attributes
      | key    | value |
      | region | US    |
    When a successful flag evaluation is performed
    Then the provider receives the following evaluation context
      | key    | value |
      | userId | 123   |
      | region | US    |
    When another successful flag evaluation is performed without context-modifying hooks
    Then the provider receives the following evaluation context
      | key    | value |
      | userId | 123   |
