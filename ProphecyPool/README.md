# ProphecyPool - Prediction Market Smart Contract

## Overview

ProphecyPool is a decentralized prediction market smart contract built on Stacks blockchain. It enables users to create predictions about future events and allows others to place wagers on those predictions. The contract is designed to facilitate transparent, trustless betting markets where outcomes are determined by the oracle who created the prediction.

## Features

- **Create Predictions**: Oracles can propose predictions with questions, context, and minimum pool requirements
- **Place Wagers**: Users can place STX bets on predictions before the deadline
- **Deadline-Based Markets**: Each prediction has a closing time after which no new wagers can be placed
- **Minimum Pool Requirements**: Predictions only resolve when they reach their minimum pooled amount
- **Wager Retrieval**: Users can retrieve their wagers if a prediction fails to meet its minimum pool
- **Oracle-Controlled Resolution**: Only the oracle who created a prediction can collect winnings when conditions are met

## Contract Architecture

### Data Structures

**Predictions Map**: Stores all prediction data indexed by prediction ID
```
{
  oracle: principal,              // Address of the prediction creator
  question: (string-ascii 100),   // The prediction question
  context: (string-ascii 500),    // Additional context or details
  minimum-pool: uint,             // Minimum STX required to resolve
  closing-time: uint,             // Block height deadline
  total-pooled: uint,             // Current total wagered amount
  resolved: bool,                 // Whether prediction is resolved
  open: bool                       // Whether accepting new wagers
}
```

**Wagers Map**: Tracks individual bets
```
{prediction-id: uint, bettor: principal} → uint (wager amount)
```

**Oracle Predictions Map**: Maintains lists of predictions per oracle
```
principal → (list 100 uint) [prediction IDs]
```

### Constants

- `contract-oracle`: Set to transaction sender at deployment
- Error codes (u300-u310) for various failure conditions

## Public Functions

### `create-prediction`

Creates a new prediction market.

**Parameters:**
- `question` (string-ascii 100): The prediction question
- `context` (string-ascii 500): Additional context or rules
- `minimum-pool` (uint): Minimum STX required to be wagered
- `duration` (uint): Number of blocks until the prediction closes

**Returns:** `(ok prediction-id)` or error

**Requirements:**
- Minimum pool must be greater than 0
- Duration must be greater than 0

**Example:** An oracle might create a prediction asking "Will Bitcoin exceed $50,000 by end of Q1?" with a minimum pool of 1000 STX and a duration of 100,000 blocks.

### `place-wager`

Places a wager on an open prediction.

**Parameters:**
- `prediction-id` (uint): ID of the target prediction
- `wager-amount` (uint): Amount of STX to wager

**Returns:** `(ok true)` or error

**Requirements:**
- Prediction must be open
- Current block height must be before closing time
- Wager amount must be greater than 0
- Caller must transfer the wager amount in STX

**Notes:** Multiple wagers from the same bettor on the same prediction are accumulated.

### `collect-winnings`

Allows the oracle to collect the total pooled amount when conditions are met.

**Parameters:** None (uses prediction-id context)

**Returns:** `(ok true)` or error

**Requirements:**
- Caller must be the oracle who created the prediction
- Prediction must still be marked as open
- Current block height must be at or past closing time
- Total pooled amount must meet or exceed minimum pool
- Prediction must not already be resolved

**Notes:** Once called, the prediction is marked as resolved and closed. The oracle receives all pooled STX.

### `retrieve-wager`

Allows bettors to recover their wagers if the prediction fails to meet minimum requirements.

**Parameters:** 
- `prediction-id` (uint): ID of the prediction

**Returns:** `(ok true)` or error

**Requirements:**
- Prediction must still be open
- Current block height must be at or past closing time
- Total pooled amount must be below minimum pool
- Caller must have placed a wager

**Notes:** This function enables fair recovery of funds if insufficient interest is shown in a prediction.

### `close-prediction`

Allows the oracle to close a prediction without resolution (typically if no wagers were placed).

**Parameters:**
- `prediction-id` (uint): ID of the prediction

**Returns:** `(ok true)` or error

**Requirements:**
- Caller must be the oracle who created the prediction
- Prediction must still be open
- Total pooled amount must be exactly 0

**Notes:** Useful for cleaning up abandoned predictions with no activity.

## Read-Only Functions

### `get-prediction`
Retrieves full details of a prediction by ID.

### `get-wager`
Returns the wager amount a specific bettor has placed on a prediction (defaults to 0 if none).

### `get-oracle-predictions`
Returns the list of prediction IDs created by an oracle.

### `get-prediction-index`
Returns the next available prediction ID.

### `is-prediction-closed`
Checks if a prediction's deadline has passed.

### `is-minimum-met`
Checks if a prediction has reached its minimum pool requirement.

## Workflow Examples

### Successful Resolution Flow

1. Oracle creates a prediction with 1000 STX minimum and 50,000 block duration
2. Multiple users place wagers that total 2500 STX
3. After 50,000 blocks pass, oracle calls `collect-winnings`
4. Oracle receives all 2500 STX
5. Prediction is marked as resolved and closed

### Failed Prediction Flow

1. Oracle creates a prediction with 1000 STX minimum
2. Only one user wagers 300 STX
3. Deadline passes
4. Users call `retrieve-wager` to recover their funds
5. Oracle can call `close-prediction` to clean up

## Error Handling

The contract uses typed error codes for various failure conditions:

| Code | Error | Cause |
|------|-------|-------|
| u300 | err-oracle-only | Only oracle can perform this action |
| u301 | err-prediction-not-found | Prediction ID doesn't exist |
| u302 | err-prediction-duplicate | Prediction already exists |
| u303 | err-deadline-passed | Cannot wager after deadline |
| u304 | err-still-open | Deadline hasn't passed yet |
| u305 | err-minimum-not-met | Pooled amount below minimum |
| u306 | err-minimum-met | Pooled amount meets minimum |
| u307 | err-invalid-wager | Wager amount invalid |
| u308 | err-no-wager-found | No wager exists for caller |
| u309 | err-send-failed | STX transfer failed |
| u310 | err-bad-parameters | Invalid input parameters |

## Security Considerations

- **Oracle Trust Model**: The contract relies on oracles being honest about outcomes. Consider implementing dispute resolution or decentralized oracle mechanisms for production use.
- **Integer Overflow**: The contract uses standard Clarity unsigned integers; monitor for potential overflow in large pools.
- **As-Contract Context**: Uses `as-contract` for secure token transfers to ensure the contract handles funds properly.
- **State Consistency**: The contract maintains consistency between predictions map and wagers map through atomic operations.

## Usage Notes

- Predictions are immutable once created; only the open and resolved flags can change
- Each prediction can have up to 100 entries in the oracle-predictions list
- Wager amounts accumulate if the same bettor places multiple wagers
- The contract does not implement native arbitration—disputes must be handled externally

## Future Enhancements

- Dispute resolution mechanism for contested outcomes
- Support for multiple outcomes per prediction
- Automated market maker functionality
- Fee mechanisms for oracle incentives
- Integration with external data feeds