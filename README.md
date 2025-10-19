# offset-batch

A Clarity smart contract for managing large-scale carbon credit batch processing and distribution on the Stacks blockchain.

## Overview

offset-batch is a comprehensive carbon credit management system that enables organizations and individuals to create, transfer, and retire carbon credits in a transparent and verifiable manner. The contract supports batch operations for efficient large-scale credit distribution and maintains detailed records of all credit movements and retirements.

## Features

- **Batch Creation**: Create carbon credit batches with customizable total credits, vintage year, and project identification
- **Credit Transfer**: Transfer credits between users within a batch with built-in validation
- **Credit Retirement**: Permanently retire credits from circulation with reason tracking
- **Batch Distribution**: Distribute credits to up to 50 recipients in a single transaction
- **Batch Status Management**: Control batch lifecycle with active/closed states
- **Comprehensive Tracking**: Track all credit movements, retirements, and global statistics
- **Retirement Records**: Maintain detailed records of all credit retirements with timestamps and reasons
- **Global Statistics**: Real-time tracking of total minted, retired, and active credits across all batches

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 3
- **Contract Name**: offset-batch
- **Version**: 1.0.0

### Data Structures

**Batches**
- Batch ID (auto-incrementing)
- Creator principal
- Total credits, available credits, retired credits
- Vintage year and project ID
- Status (active/closed)
- Creation block height

**User Credits**
- Per-user, per-batch credit holdings
- Separate tracking of active and retired credits

**Retirements**
- Unique retirement IDs per batch
- User, amount, reason, and timestamp
- Immutable retirement records

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js (v14 or higher)
- A Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd offset-batch
```

2. Navigate to the contract directory:
```bash
cd offset-batch_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
clarinet test
```

5. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### Creating a Carbon Credit Batch

```clarity
;; Create a batch of 10,000 carbon credits from a 2023 project
(contract-call? .offset-batch create-batch u10000 u2023 "PROJECT-ABC-2023")
;; Returns: (ok u0) - batch ID 0
```

### Transferring Credits

```clarity
;; Transfer 500 credits from batch 0 to another user
(contract-call? .offset-batch transfer-credits
  u0
  u500
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (ok true)
```

### Retiring Credits

```clarity
;; Retire 100 credits to offset company emissions
(contract-call? .offset-batch retire-credits
  u0
  u100
  "Q1 2024 company emissions offset")
;; Returns: (ok u0) - retirement ID
```

### Batch Distribution

```clarity
;; Distribute credits to multiple recipients at once
(contract-call? .offset-batch batch-distribute
  u0
  (list
    { recipient: 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM, amount: u100 }
    { recipient: 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG, amount: u200 }
    { recipient: 'ST2JHG361ZXG51QTKY2NQCVBPPRRE2KZB1HR05NNC, amount: u150 }
  ))
;; Returns: (ok (list true true true))
```

### Closing a Batch

```clarity
;; Close a batch to prevent further transfers (only creator can close)
(contract-call? .offset-batch close-batch u0)
;; Returns: (ok true)
```

### Querying Batch Information

```clarity
;; Get batch details
(contract-call? .offset-batch get-batch u0)

;; Get user's credits in a batch
(contract-call? .offset-batch get-user-credits
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  u0)

;; Get retirement details
(contract-call? .offset-batch get-retirement u0 u0)

;; Get global statistics
(contract-call? .offset-batch get-global-stats)
```

## Contract Functions Documentation

### Public Functions

#### `create-batch`
Creates a new carbon credit batch.

**Parameters:**
- `total-credits` (uint): Total number of credits in the batch
- `vintage-year` (uint): Year the carbon credits were generated
- `project-id` (string-ascii 64): Unique project identifier

**Returns:** `(response uint uint)` - Batch ID on success

**Errors:**
- `err-invalid-amount (u103)`: Total credits must be greater than 0
- `err-batch-already-exists (u105)`: Batch ID collision (unlikely)

#### `transfer-credits`
Transfers credits from the sender to a recipient within a batch.

**Parameters:**
- `batch-id` (uint): The batch containing the credits
- `amount` (uint): Number of credits to transfer
- `recipient` (principal): Recipient's principal address

**Returns:** `(response bool uint)` - True on success

**Errors:**
- `err-not-found (u101)`: Batch does not exist
- `err-invalid-amount (u103)`: Amount must be greater than 0
- `err-insufficient-credits (u104)`: Sender has insufficient credits
- `err-invalid-status (u107)`: Batch is not active

#### `retire-credits`
Permanently retires credits from circulation.

**Parameters:**
- `batch-id` (uint): The batch containing the credits
- `amount` (uint): Number of credits to retire
- `reason` (string-ascii 256): Reason for retirement

**Returns:** `(response uint uint)` - Retirement ID on success

**Errors:**
- `err-not-found (u101)`: Batch does not exist
- `err-invalid-amount (u103)`: Amount must be greater than 0
- `err-insufficient-credits (u104)`: User has insufficient credits
- `err-invalid-status (u107)`: Batch is not active

#### `batch-distribute`
Distributes credits to multiple recipients in a single transaction. Only the batch creator can perform batch distribution.

**Parameters:**
- `batch-id` (uint): The batch to distribute from
- `recipients` (list 50): List of recipient/amount pairs (max 50)

**Returns:** `(response (list 50 bool) uint)` - List of distribution results

**Errors:**
- `err-not-found (u101)`: Batch does not exist
- `err-unauthorized (u102)`: Only batch creator can distribute
- `err-invalid-status (u107)`: Batch is not active

#### `close-batch`
Closes a batch to prevent further transfers. Only retirements are allowed after closing.

**Parameters:**
- `batch-id` (uint): The batch to close

**Returns:** `(response bool uint)` - True on success

**Errors:**
- `err-not-found (u101)`: Batch does not exist
- `err-unauthorized (u102)`: Only batch creator can close
- `err-invalid-status (u107)`: Batch is not active

### Read-Only Functions

#### `get-batch`
Retrieves batch information.

**Parameters:**
- `batch-id` (uint): The batch ID

**Returns:** Batch details or none

#### `get-user-credits`
Gets a user's credit balance in a specific batch.

**Parameters:**
- `user` (principal): User's principal address
- `batch-id` (uint): The batch ID

**Returns:** Credit balance and retired amount or none

#### `get-retirement`
Retrieves retirement record details.

**Parameters:**
- `batch-id` (uint): The batch ID
- `retirement-id` (uint): The retirement ID

**Returns:** Retirement details or none

#### `get-total-batches`
Returns the total number of batches created.

**Returns:** Total batch count

#### `get-global-stats`
Returns global statistics across all batches.

**Returns:** Object containing:
- `total-batches`: Total number of batches
- `total-credits-minted`: Total credits created
- `total-credits-retired`: Total credits retired
- `total-credits-active`: Currently active credits

#### `get-batch-retirement-count`
Gets the number of retirements for a batch.

**Parameters:**
- `batch-id` (uint): The batch ID

**Returns:** Retirement count

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `offset-batch_contract/settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Review and configure mainnet settings in `offset-batch_contract/settings/Mainnet.toml`

2. Ensure thorough testing on testnet before mainnet deployment

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

4. Verify the contract deployment on a Stacks explorer

### Post-Deployment Verification

After deployment, verify the contract by:
- Checking the contract address on a block explorer
- Testing read-only functions to ensure proper initialization
- Creating a test batch to verify core functionality
- Monitoring the first few transactions for any issues

## Security Notes

### Access Control
- **Batch Creation**: Any user can create a batch and becomes the batch creator
- **Batch Distribution**: Only the batch creator can distribute credits in bulk
- **Batch Closing**: Only the batch creator can close their batch
- **Credit Transfer**: Any user with sufficient credits can transfer
- **Credit Retirement**: Any user with sufficient credits can retire their own credits

### Important Considerations

1. **Irreversible Retirements**: Credit retirements are permanent and cannot be reversed. Users should verify amounts before retiring credits.

2. **Batch Status**: Closed batches cannot be reopened. The close operation is irreversible.

3. **No Central Authority**: There is no contract owner role for managing batches after creation. Each batch is controlled by its creator.

4. **Credit Conservation**: The contract enforces that credits cannot be created or destroyed except through official mint (create-batch) and retirement operations.

5. **Integer Overflow Protection**: Clarity's built-in overflow protection prevents arithmetic errors in credit calculations.

6. **Input Validation**: All public functions validate inputs to prevent invalid states:
   - Amounts must be greater than zero
   - Users must have sufficient credits for transfers and retirements
   - Batch status is checked before operations

7. **Distribution Limits**: Batch distribution is limited to 50 recipients per transaction to prevent block size issues.

### Best Practices

- Always verify batch information before transferring or retiring credits
- Keep records of retirement IDs and reasons for audit purposes
- Test all operations on testnet before using on mainnet
- Use descriptive project IDs and retirement reasons for transparency
- Consider implementing additional access controls in wrapper contracts for enterprise use cases

### Audit Recommendations

Before production use, consider:
- Professional security audit of the contract code
- Stress testing with large batches and multiple concurrent users
- Integration testing with frontend applications
- Documentation of all business logic and use cases
- Incident response plan for potential issues

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation requires contract owner (currently unused) |
| u101 | err-not-found | Batch not found |
| u102 | err-unauthorized | User not authorized for this operation |
| u103 | err-invalid-amount | Amount must be greater than zero |
| u104 | err-insufficient-credits | User has insufficient credits |
| u105 | err-batch-already-exists | Batch ID already exists |
| u106 | err-batch-retired | Batch has been retired (currently unused) |
| u107 | err-invalid-status | Batch status does not allow this operation |

## License

Please refer to the LICENSE file in the repository for licensing information.

## Contributing

Contributions are welcome. Please follow these guidelines:
1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with a clear description

## Support

For issues, questions, or contributions, please open an issue in the project repository.
