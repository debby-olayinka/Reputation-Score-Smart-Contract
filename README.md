# Reputation Score Smart Contract

A comprehensive Clarity smart contract for managing user reputation scores with automatic decay, access controls, and detailed tracking mechanisms.

## Overview

The Reputation Score Contract provides a robust system for tracking and managing user reputation on the Stacks blockchain. It features time-based score decay, role-based access control, batch operations, and comprehensive audit trails.

## Key Features

### Core Functionality
- **User Initialization**: Create new users with customizable initial reputation scores (0-1000)
- **Score Updates**: Modify reputation with positive/negative changes and action descriptions
- **Automatic Decay**: Time-based reputation decay to prevent score stagnation
- **Batch Operations**: Update multiple users efficiently in a single transaction

### Advanced Features
- **Access Control**: Owner and authorized updater permission system
- **Score Validation**: Enforces minimum (0) and maximum (1000) score limits
- **History Tracking**: Complete audit trail of all reputation changes with timestamps
- **Statistics**: Tracks total interactions, positive/negative feedback per user
- **Configurable Decay**: Adjustable decay rates and time periods

## Contract Architecture

### Constants
- `MIN_SCORE`: 0 (minimum reputation score)
- `MAX_SCORE`: 1000 (maximum reputation score)
- `DEFAULT_DECAY_RATE`: 5% per decay period
- `DECAY_PERIOD`: 144 blocks (~1 day with 10-minute blocks)

### Data Structures

**User Reputation Map:**
```clarity
{
  score: uint,              // Current reputation score
  last-updated: uint,       // Block height of last update
  total-interactions: uint, // Total number of interactions
  positive-feedback: uint,  // Count of positive interactions
  negative-feedback: uint   // Count of negative interactions
}
```

**History Tracking:**
```clarity
{
  score: uint,                    // Score at time of action
  action: (string-ascii 50)       // Description of the action
}
```

## Public Functions

### User Management
- `initialize-user(user: principal, initial-score: uint)` - Create new user with initial score
- `update-reputation(user: principal, score-change: int, action: string)` - Update user's reputation
- `batch-update-reputation(updates: list)` - Update multiple users in one transaction

### Administrative Functions
- `add-authorized-updater(updater: principal)` - Grant update permissions
- `remove-authorized-updater(updater: principal)` - Revoke update permissions
- `set-decay-parameters(enabled: bool, rate: uint)` - Configure decay settings
- `transfer-ownership(new-owner: principal)` - Transfer contract ownership

## Read-Only Functions

### Data Access
- `get-reputation(user: principal)` - Get current reputation (with decay applied)
- `get-user-data(user: principal)` - Get complete user data
- `get-user-history(user: principal, block: uint)` - Get historical reputation data
- `user-exists(user: principal)` - Check if user is registered

### Contract Information
- `get-contract-stats()` - Get contract statistics and settings
- `is-authorized(user: principal)` - Check if user has update permissions
- `get-contract-owner()` - Get current contract owner

## Usage Examples

### Deploy and Initialize
```clarity
;; Deploy contract (owner is automatically set to deployer)

;; Initialize a new user
(contract-call? .reputation-contract initialize-user 'SP1234... u500)
```

### Update Reputation
```clarity
;; Positive feedback
(contract-call? .reputation-contract update-reputation 'SP1234... 50 "completed-task")

;; Negative feedback  
(contract-call? .reputation-contract update-reputation 'SP1234... -25 "missed-deadline")
```

### Batch Updates
```clarity
(contract-call? .reputation-contract batch-update-reputation 
  (list 
    { user: 'SP1234..., change: 10, action: "good-review" }
    { user: 'SP5678..., change: -5, action: "late-delivery" }
  )
)
```

### Check Reputation
```clarity
;; Get current reputation (with decay applied)
(contract-call? .reputation-contract get-reputation 'SP1234...)

;; Get full user data
(contract-call? .reputation-contract get-user-data 'SP1234...)
```

## Access Control

### Roles
1. **Contract Owner**: Full administrative control, can manage authorized updaters
2. **Authorized Updaters**: Can initialize users and update reputation scores
3. **Public**: Can read reputation data and contract statistics

### Permission Management
```clarity
;; Add authorized updater (owner only)
(contract-call? .reputation-contract add-authorized-updater 'SP-UPDATER...)

;; Remove authorized updater (owner only)
(contract-call? .reputation-contract remove-authorized-updater 'SP-UPDATER...)
```

## Decay Mechanism

The contract implements automatic reputation decay to prevent score inflation:

- **Decay Period**: 144 blocks (~1 day)
- **Default Rate**: 5% per period
- **Calculation**: Applied when reputation is queried or updated
- **Configurable**: Owner can adjust decay parameters

## Error Codes

- `u100`: Unauthorized access
- `u101`: Invalid score (outside 0-1000 range)
- `u102`: User not found
- `u103`: User already exists
- `u104`: Invalid decay parameters
- `u105`: Invalid input data

## Security Features

- **Input Validation**: All inputs are sanitized and validated
- **Access Control**: Role-based permissions for sensitive operations
- **Overflow Protection**: Safe arithmetic operations
- **Principal Validation**: Prevents operations with invalid addresses
- **Atomic Updates**: State changes are atomic and consistent

## Gas Optimization

- **Efficient Data Structures**: Optimized map structures for minimal storage
- **Batch Operations**: Reduce transaction costs with bulk updates
- **Read-Only Functions**: No gas costs for data queries
- **Lazy Decay**: Decay calculated on-demand rather than continuously

## Integration Guide

1. **Deploy** the contract to Stacks blockchain
2. **Initialize** users with `initialize-user`
3. **Grant permissions** to trusted updaters with `add-authorized-updater`
4. **Update reputation** based on user actions
5. **Query reputation** data as needed for your application

## Best Practices

- Initialize users before attempting reputation updates
- Use descriptive action strings for better audit trails
- Regularly review authorized updaters
- Monitor contract statistics for usage patterns
- Consider decay settings based on your use case

